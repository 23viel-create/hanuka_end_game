import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/data/station5_riddle.dart';
import 'package:hanukkah_hunt/data/station7_questions.dart';
import 'package:hanukkah_hunt/main.dart';
import 'package:hanukkah_hunt/screens/stations/station_5_screen.dart';
import 'package:hanukkah_hunt/services/gemini_service.dart';
import 'package:hanukkah_hunt/services/image_capture_service.dart';
import 'package:hanukkah_hunt/services/station_services.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:hanukkah_hunt/utils/hebrew.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 1x1 transparent PNG so Image.memory can decode it.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class FakeCapture extends ImageCaptureService {
  int captures = 0;

  @override
  Future<CapturedImage?> capture({
    ImageSource source = ImageSource.camera,
  }) async {
    captures++;
    return CapturedImage(path: '/fake/photo$captures.jpg', bytes: _png);
  }

  @override
  Future<CapturedImage?> retrieveLostImage() async => null;
}

/// Gemini stub: replies with [verdicts] in order.
class GeminiStub {
  GeminiStub(this.verdicts);
  final List<String> verdicts;
  int calls = 0;

  GeminiService create(String apiKey) => GeminiService(
    apiKey: apiKey,
    client: MockClient((http.Request req) async {
      final text = verdicts[calls++ % verdicts.length];
      if (text.startsWith('HTTP ')) {
        return http.Response('error', int.parse(text.substring(5)));
      }
      return http.Response(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': text},
                ],
              },
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

const _pass = '{"confidence": 90, "passed": true, "reason": "נראה מצוין"}';
const _fail =
    '{"confidence": 20, "passed": false, "reason": "רואים רק 3 סביבונים"}';

Future<GameState> pumpAt(
  WidgetTester tester, {
  required int station,
  GeminiStub? gemini,
  FakeCapture? capture,
  String groupWord = 'מכבים',
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);

  late GameState state;
  await tester.runAsync(() async {
    state = await GameState.load();
    state.unlockAdmin(GameState.adminPin);
    await state.startGame(startStation: 4, groupWord: groupWord, apiKey: 'KEY');
    await state.adminJumpToStation(station);
    state.lockAdmin();
  });
  final stub = gemini ?? GeminiStub([_pass]);
  final cap = capture ?? FakeCapture();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<GameState>.value(value: state),
        Provider<StationServices?>.value(
          value: StationServices(gemini: stub.create, capture: () => cap),
        ),
      ],
      child: const HanukkahHuntApp(),
    ),
  );
  await tester.pumpAndSettle();
  return state;
}

Future<void> tapText(WidgetTester tester, String text) async {
  final f = find.text(text).first;
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Hebrew helpers & data', () {
    test('middle (shamash) letters match SPEC', () {
      const expected = {
        'חנוכה': 'ו',
        'מכבים': 'ב',
        'מלחמה': 'ח',
        'חשמונאי': 'ו',
        'שלהבת': 'ה',
      };
      for (final e in expected.entries) {
        expect(middleLetters(e.key), {e.value}, reason: e.key);
      }
      expect(GameState.groupWords.toSet(), expected.keys.toSet());
    });

    test('startsWithLetter ignores niqqud and spaces', () {
      expect(startsWithLetter(' חֲנֻכִּיָּה', 'ח'), isTrue);
      expect(startsWithLetter('נר', 'ח'), isFalse);
      expect(isHebrewWord('cup'), isFalse);
    });

    test('riddle has all five words and ends with the hint', () {
      for (final w in GameState.groupWords) {
        expect(station5Riddle, contains(w));
      }
      expect(station5Riddle.trimRight().endsWith(station5Hint), isTrue);
      expect(station5Hint, 'תזכרו שמותר להשתמש רק בשמש');
    });

    test('quiz has 10 valid questions', () {
      expect(station7Questions, hasLength(10));
      expect(station7Questions.every((q) => q.isValid), isTrue);
    });

    test('station 5 validation', () {
      expect(Station5Screen.validateWord(' מכבים ', 'מכבים'), isNull);
      expect(Station5Screen.validateWord('חנוכה', 'מכבים'), isNotNull);
      expect(Station5Screen.isCorrectLetter('ב', 'מכבים'), isTrue);
      expect(Station5Screen.isCorrectLetter('כ', 'מכבים'), isFalse);
    });
  });

  group('photo station (2)', () {
    testWidgets('pass → success → next station', (tester) async {
      final state = await pumpAt(tester, station: 2);
      expect(find.text('5 סביבונים מסתובבים'), findsOneWidget);
      await tapText(tester, 'צלמו תמונה');
      expect(find.text('נראה מצוין'), findsOneWidget);
      await tapText(tester, 'המשך לתחנה הבאה');
      expect(state.currentStation, 7); // route from 4: 4,1,2,7,...
    });

    testWidgets('fail shows reason, retry and guide override', (tester) async {
      final gemini = GeminiStub([_fail, _pass]);
      final capture = FakeCapture();
      final state = await pumpAt(
        tester,
        station: 2,
        gemini: gemini,
        capture: capture,
      );
      await tapText(tester, 'צלמו תמונה');
      expect(find.text('רואים רק 3 סביבונים'), findsOneWidget);
      expect(find.text('נסה שוב'), findsOneWidget);
      expect(find.text('אישור מדריך (סריקת QR)'), findsOneWidget);

      await tapText(tester, 'נסה שוב'); // retakes the photo
      expect(capture.captures, 2);
      expect(gemini.calls, 2);
      expect(find.text('נראה מצוין'), findsOneWidget);
      expect(state.currentStation, 2);
    });

    testWidgets('server error: retry resends the same photo', (tester) async {
      final capture = FakeCapture();
      // maxAttempts is 2, so two 503s make the first check fail.
      final gemini = GeminiStub(['HTTP 503', 'HTTP 503', _pass]);
      await pumpAt(tester, station: 6, capture: capture, gemini: gemini);
      await tapText(tester, 'צלמו תמונה');
      expect(
        find.text('שירות הבדיקה עמוס כרגע. נסו שוב בעוד רגע.'),
        findsOneWidget,
      );
      await tapText(tester, 'נסה שוב');
      expect(capture.captures, 1);
      expect(gemini.calls, 3);
      expect(find.text('נראה מצוין'), findsOneWidget);
    });
  });

  group('station 1', () {
    testWidgets('local letter check, then AI pass for a slot', (tester) async {
      final gemini = GeminiStub([_pass]);
      final state = await pumpAt(tester, station: 1, gemini: gemini);
      expect(find.text('אושרו 0 מתוך 5'), findsOneWidget);

      // Photo for ח, but a word starting with the wrong letter.
      await tapText(tester, 'צילום');
      await tester.enterText(find.byType(TextField).first, 'נר');
      await tapText(tester, 'בדיקה');
      expect(find.text('המילה "נר" לא מתחילה באות ח'), findsOneWidget);
      expect(gemini.calls, 0);

      await tester.enterText(find.byType(TextField).first, 'חנוכייה');
      await tapText(tester, 'נסה שוב');
      expect(gemini.calls, 1);
      expect(state.station1Status['ח'], 'passed');
      expect(state.station1Words['ח'], 'חנוכייה');
      expect(state.station1Photos['ח'], '/fake/photo1.jpg');
    });
  });

  group('station 5', () {
    testWidgets('wrong word is rejected before scanning', (tester) async {
      await pumpAt(tester, station: 5);
      await tester.scrollUntilVisible(find.byType(TextField), 300);
      await tester.enterText(find.byType(TextField), 'חנוכה');
      await tapText(tester, 'סרוק את הברקוד');
      expect(
        find.text('זו לא המילה של הקבוצה שלכם. קראו שוב את החידה.'),
        findsOneWidget,
      );
    });
  });

  group('station 7', () {
    Future<void> answer(WidgetTester tester, {required bool correct}) async {
      final q = station7Questions.firstWhere(
        (q) => find.text(q.question).evaluate().isNotEmpty,
      );
      final i = correct ? q.correctIndex : (q.correctIndex + 1) % 4;
      await tester.tap(find.byKey(ValueKey('option-$i')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> start(WidgetTester tester) async {
      final f = find.text('התחל שאלות');
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pump(); // no settle: the 10s timer is running
    }

    testWidgets('3 correct answers complete the station', (tester) async {
      final state = await pumpAt(tester, station: 7);
      expect(find.byType(Image), findsOneWidget);
      await start(tester);
      expect(find.text('שאלה 1 מתוך 3'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await answer(tester, correct: true);
      }
      expect(state.currentStation, 3); // route from 4: ...,7,3,...
    });

    testWidgets('wrong answer returns to the image', (tester) async {
      final state = await pumpAt(tester, station: 7);
      await start(tester);
      await answer(tester, correct: true);
      expect(find.text('שאלה 2 מתוך 3'), findsOneWidget);
      await answer(tester, correct: false);
      expect(find.text('התחל שאלות'), findsOneWidget);
      expect(state.currentStation, 7);
    });

    testWidgets('timeout returns to the image', (tester) async {
      await pumpAt(tester, station: 7);
      await start(tester);
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('שאלה 1 מתוך 3'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(find.text('התחל שאלות'), findsOneWidget);
    });
  });
}

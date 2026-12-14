import 'dart:io';

import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

import 'package:hanukkah_hunt/data/station5_riddle.dart';
import 'package:hanukkah_hunt/data/station_content.dart';
import 'package:hanukkah_hunt/data/station7_questions.dart';
import 'package:hanukkah_hunt/models/station_info.dart';
import 'package:hanukkah_hunt/screens/run_to_guide_screen.dart';
import 'package:hanukkah_hunt/services/image_capture_service.dart';
import 'package:hanukkah_hunt/screens/stations/station_5_screen.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:hanukkah_hunt/utils/hebrew.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

    test('catchy player-facing names; numbers only in admin labels', () {
      const names = {
        1: 'צייד האותיות',
        2: 'אתגר הסביבונים',
        3: 'מגדל הכוסות',
        4: 'אתגר מקלות הסושי',
        5: 'המילה הסודית',
        6: 'נר בבקבוק',
        7: 'באנו חושך לגרש',
      };
      for (final e in names.entries) {
        expect(StationInfo.of(e.key).title, e.value);
        expect(StationInfo.of(e.key).adminLabel, '${e.value} (${e.key})');
      }
    });

    test('station 5 instruction text', () {
      expect(
        station5Riddle,
        contains(
          'ועכשיו תורכם! קיבלתם מהמדריך חבילה של 15 קלפים עם אותיות. '
          'בעזרת האותיות שבקלפים תוכלו להרכיב מילה סודית אחת מתוך הסיפור '
          'שלמעלה. הרכיבו את המילה, הקלידו אותה למטה, ולאחר מכן סרקו את '
          'הברקוד של הקלף הנכון.\nתזכרו שמותר להשתמש רק בשמש',
        ),
      );
      // Story untouched.
      expect(
        station5Riddle,
        startsWith('לפני יותר מאלפיים שנה, יצאו המכבים למלחמה על חירות ישראל'),
      );
      expect(Station5Screen.guideCallout, contains('15 קלפי האותיות'));
    });

    test('lost-photo recovery is Android-only (skipped on Web/iOS)', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        // Would throw MissingPluginException if it reached the plugin.
        expect(await ImageCaptureService().retrieveLostImage(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    test('quiz has 10 valid questions', () {
      expect(station7Questions, hasLength(10));
      expect(station7Questions.every((q) => q.isValid), isTrue);
      expect(
        station7Questions.map((q) => q.question).toSet(),
        hasLength(10),
        reason: 'no duplicate questions',
      );
    });

    test('quiz correct answers match the answer key', () {
      // question → correct option text, as provided for the real image.
      const key = {
        'כמה סופגניות יש על הצלחת הלבנה?': '4',
        'כמה סביבונים מונחים בקדמת השולחן?': '5',
        'באיזה צבע הסביבון האמצעי?': 'ירוק',
        'באיזה צבע הנר הכי ימני בחנוכייה?': 'לבן',
        'באיזה צבע הנר הכי שמאלי בחנוכייה?': 'כחול',
        'אילו שני פריטים מונחים בפינה השמאלית התחתונה של השולחן?': 'חרב וקשת',
        'באיזה צד של החלון מופיע הירח?': 'צד ימין',
        'באיזה צבע הווילונות שבצידי החלון?': 'כחול',
        'כמה מטבעות זהב מונחים על השולחן מחוץ לקערה הכחולה?': '1',
        'באיזה צבע הצלחת שעליה מונחות הסופגניות?': 'לבן',
      };
      expect(
        station7Questions.map((q) => q.question).toSet(),
        key.keys.toSet(),
      );
      for (final q in station7Questions) {
        expect(q.options[q.correctIndex], key[q.question], reason: q.question);
      }
    });

    test('station 7 image asset exists and is declared', () {
      expect(station7ImageAsset, 'assets/images/hanukkah_quiz.jpg');
      expect(File(station7ImageAsset).existsSync(), isTrue);
      expect(File('assets/images/hanukkah_quiz.png').existsSync(), isFalse);
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('assets/images/'),
      );
    });

    test('station 5 validation', () {
      expect(Station5Screen.validateWord(' מכבים ', 'מכבים'), isNull);
      expect(Station5Screen.validateWord('חנוכה', 'מכבים'), isNotNull);
      expect(Station5Screen.isCorrectLetter('ב', 'מכבים'), isTrue);
      expect(Station5Screen.isCorrectLetter('כ', 'מכבים'), isFalse);
    });
  });

  group('photo station (2)', () {
    testWidgets('pass → transition screen → next station', (tester) async {
      final state = await pumpAt(tester, station: 2);
      expect(find.text('אתגר הסביבונים'), findsWidgets);
      // Numbered physical steps are shown.
      expect(find.text('גשו לתחנה הפיזית ובצעו את המשימה.'), findsOneWidget);
      await tapText(tester, 'צלמו תמונה');

      // AI pass → celebratory transition with directions (route from 4:
      // 4,1,2,7,3,6,5).
      expect(state.phase, GamePhase.transition);
      expect(find.text('כל הכבוד! עברתם את אתגר הסביבונים'), findsOneWidget);
      expect(
        find.text('היעד הבא שלכם: באנו חושך לגרש — גשו לתחנה הפיזית!'),
        findsOneWidget,
      );
      await tapText(tester, 'המשך לתחנה הבאה');
      expect(state.phase, GamePhase.station);
      expect(state.currentStation, 7);
    });

    for (final id in [2, 3, 4, 6]) {
      testWidgets('station $id: AI approval completes it — no guide scan', (
        tester,
      ) async {
        final state = await pumpAt(tester, station: id);
        await tapText(tester, 'צלמו תמונה');
        expect(state.phase, GamePhase.transition);
        expect(state.currentStation, id);
        expect(find.text('המשך לתחנה הבאה'), findsOneWidget);
        expect(find.textContaining('גשו למדריך וקבלו'), findsNothing);
      });
    }

    for (final id in [4, 3]) {
      testWidgets('station $id: optional guide override still works', (
        tester,
      ) async {
        final state = await pumpAt(
          tester,
          station: id,
          gemini: GeminiStub([verdictFail]),
          keepAdmin: true,
        );
        // Available before any photo...
        expect(find.text('אישור מדריך (סריקת QR)'), findsOneWidget);
        // ...and after an AI rejection (inside the failure panel).
        await tapText(tester, 'צלמו תמונה');
        expect(state.phase, GamePhase.station);
        expect(find.text('אישור מדריך (סריקת QR)'), findsOneWidget);
        // The guide's pass (simulated here) advances the team.
        await tapText(tester, 'אישור מדריך (סריקת QR)');
        await tapText(tester, 'סימולציית מעבר מדריך (מנהל)');
        expect(state.phase, GamePhase.transition);
      });
    }

    test('no regular station instructs players to get guide approval', () {
      for (final c in photoStations.values) {
        for (final line in [...c.instructions, ...c.steps]) {
          expect(line, isNot(contains('קבלו ממנו אישור')), reason: c.title);
          expect(line, isNot(contains('בפיקוח מדריך')), reason: c.title);
        }
      }
    });

    testWidgets('verdictFail shows reason, retry and guide override', (
      tester,
    ) async {
      final gemini = GeminiStub([verdictFail, verdictPass]);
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
      expect(state.phase, GamePhase.transition);
      expect(state.currentStation, 2);
    });

    testWidgets('server error: retry resends the same photo', (tester) async {
      final capture = FakeCapture();
      // maxAttempts is 2, so two 503s make the first check verdictFail.
      final gemini = GeminiStub(['HTTP 503', 'HTTP 503', verdictPass]);
      await pumpAt(tester, station: 6, capture: capture, gemini: gemini);
      await tapText(tester, 'צלמו תמונה');
      expect(
        find.text('שירות הבדיקה עמוס כרגע. נסו שוב בעוד רגע.'),
        findsOneWidget,
      );
      await tapText(tester, 'נסה שוב');
      expect(capture.captures, 1);
      expect(gemini.calls, 3);
      expect(find.text('המשך לתחנה הבאה'), findsOneWidget);
    });
  });

  group('station 1', () {
    testWidgets('local letter check, then AI verdictPass for a slot', (
      tester,
    ) async {
      final gemini = GeminiStub([verdictPass]);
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
      // Copied out of the image_picker cache into the persistent store.
      final path = state.station1Photos['ח']!;
      expect(path, contains('/station1_photos/'));
      expect(File(path).readAsBytesSync(), png);
    });
  });

  group('station 1 photos gone (e.g. Web reload)', () {
    testWidgets('unapproved slot is cleared; approved letter stays', (
      tester,
    ) async {
      final state = await pumpAt(
        tester,
        station: 1,
        prepare: (s) async {
          // Keys whose bytes no longer exist in the store.
          await s.setStation1Photo('ח', 'memory://station1_photos/gone_1');
          await s.setStation1Status('ח', 'passed');
          await s.setStation1Word('ח', 'חנוכייה');
          await s.setStation1Photo('נ', 'memory://station1_photos/gone_2');
          await s.setStation1Word('נ', 'נר');
        },
      );
      await tester.pumpAndSettle();
      expect(state.station1Status['ח'], 'passed');
      expect(state.station1Photos['ח'], isNotNull);
      expect(state.station1Photos['נ'], isNull, reason: 'retake needed');
      expect(state.station1Words['נ'], 'נר', reason: 'word kept');
    });
  });

  group('station 5 word', () {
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
    QuizQuestion current() => station7Questions.firstWhere(
      (q) => find.text(q.question).evaluate().isNotEmpty,
    );

    /// Taps an option (no settle: timers are running) and returns its index.
    Future<int> tapOption(WidgetTester tester, {required bool correct}) async {
      final q = current();
      final i = correct ? q.correctIndex : (q.correctIndex + 1) % 4;
      await tester.tap(find.byKey(ValueKey('option-$i')));
      await tester.pump();
      return i;
    }

    Color? optionColor(WidgetTester tester, int i) => tester
        .widget<FilledButton>(
          find.descendant(
            of: find.byKey(ValueKey('option-$i')),
            matching: find.byType(FilledButton),
          ),
        )
        .style
        ?.backgroundColor
        ?.resolve({});

    Future<void> start(WidgetTester tester) async {
      final f = find.text('התחל שאלות');
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pump(); // no settle: the 10s timer is running
    }

    testWidgets('correct: green + locked for 700ms, then next question', (
      tester,
    ) async {
      await pumpAt(tester, station: 7);
      await start(tester);
      expect(find.text('שאלה 1 מתוך 3'), findsOneWidget);
      final firstQuestion = current().question;

      final i = await tapOption(tester, correct: true);
      expect(optionColor(tester, i), Colors.green.shade600);
      expect(
        find.descendant(
          of: find.byKey(ValueKey('option-$i')),
          matching: find.byIcon(Icons.check_circle),
        ),
        findsOneWidget,
      );
      // Locked: tapping another option during the pause does nothing.
      await tester.tap(find.byKey(ValueKey('option-${(i + 1) % 4}')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(firstQuestion), findsOneWidget);
      expect(find.byKey(const ValueKey('quiz-failure')), findsNothing);

      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('שאלה 2 מתוך 3'), findsOneWidget);
      expect(find.text(firstQuestion), findsNothing);
    });

    testWidgets('3 correct answers → transition screen', (tester) async {
      final state = await pumpAt(tester, station: 7);
      expect(find.byType(Image), findsOneWidget);
      await start(tester);
      for (var i = 0; i < 3; i++) {
        await tapOption(tester, correct: true);
        await tester.pump(const Duration(milliseconds: 750));
      }
      await tester.pumpAndSettle();
      expect(state.phase, GamePhase.transition);
      expect(state.nextStation, 3); // route from 4: ...,7,3,...
    });

    testWidgets('wrong: red + message, stays until "חזור לתמונה"', (
      tester,
    ) async {
      final state = await pumpAt(tester, station: 7);
      await start(tester);
      await tapOption(tester, correct: true);
      await tester.pump(const Duration(milliseconds: 750));
      expect(find.text('שאלה 2 מתוך 3'), findsOneWidget);

      final i = await tapOption(tester, correct: false);
      expect(optionColor(tester, i), Colors.red.shade600);
      expect(
        find.text(
          'אופס! טעיתם — הסתכלו שוב על התמונה והתחילו מחדש את 3 השאלות',
        ),
        findsOneWidget,
      );
      // Not kicked back automatically, even well after the timer would end.
      await tester.pump(const Duration(seconds: 15));
      expect(find.text('התחל שאלות'), findsNothing);
      expect(find.text('שאלה 2 מתוך 3'), findsOneWidget);

      await tester.tap(find.text('חזור לתמונה'));
      await tester.pump();
      expect(find.text('התחל שאלות'), findsOneWidget);
      expect(state.currentStation, 7);
      expect(state.phase, GamePhase.station);
    });

    testWidgets('timeout: red banner + "חזור לתמונה"', (tester) async {
      await pumpAt(tester, station: 7);
      await start(tester);
      await tester.pump(const Duration(seconds: 5));
      expect(find.byKey(const ValueKey('quiz-failure')), findsNothing);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(
        find.text('נגמר הזמן! הסתכלו שוב על התמונה והתחילו מחדש את 3 השאלות'),
        findsOneWidget,
      );
      // Answers are locked after a timeout.
      await tapOption(tester, correct: true);
      expect(find.text('שאלה 1 מתוך 3'), findsOneWidget);
      await tester.tap(find.text('חזור לתמונה'));
      await tester.pump();
      expect(find.text('התחל שאלות'), findsOneWidget);
    });
  });

  group('station 5', () {
    testWidgets('guide callout is the first thing on screen', (tester) async {
      await pumpAt(tester, station: 5);
      final callout = find.text(Station5Screen.guideCallout);
      expect(callout, findsOneWidget);
      final riddleTitle = find.descendant(
        of: find.byType(Card),
        matching: find.text('המילה הסודית'),
      );
      expect(
        tester.getRect(callout).bottom,
        lessThan(tester.getRect(riddleTitle).top),
      );
    });

    testWidgets('final station complete → run to guide', (tester) async {
      final state = await pumpAt(tester, station: 5);
      await tester.runAsync(state.completeCurrentStation);
      await tester.pumpAndSettle();
      expect(state.phase, GamePhase.runToGuide);
      expect(find.text(RunToGuideScreen.headline), findsOneWidget);
    });
  });
}

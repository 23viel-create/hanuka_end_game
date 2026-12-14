import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/main.dart';
import 'package:hanukkah_hunt/services/gemini_service.dart';
import 'package:hanukkah_hunt/services/image_capture_service.dart';
import 'package:hanukkah_hunt/services/station1_photo_store.dart';
import 'package:hanukkah_hunt/services/station_services.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

// 1x1 transparent PNG so Image.memory can decode it.
final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class FakeCapture extends ImageCaptureService {
  int captures = 0;

  @override
  Future<CapturedImage?> capture({
    ImageSource source = ImageSource.camera,
  }) async {
    captures++;
    return CapturedImage(path: '/fake/photo$captures.jpg', bytes: png);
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

const verdictPass =
    '{"confidence": 90, "passed": true, "reason": "נראה מצוין"}';
const verdictFail =
    '{"confidence": 20, "passed": false, "reason": "רואים רק 3 סביבונים"}';

/// A photo store in a fresh temp directory, deleted after the test.
Station1PhotoStore tempPhotoStore() {
  final dir = Directory.systemTemp.createTempSync('station1_test_');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return Station1PhotoStore(baseDirectoryPath: () async => dir.path);
}

Future<GameState> pumpAt(
  WidgetTester tester, {
  required int? station,
  bool keepAdmin = false,
  GeminiStub? gemini,
  FakeCapture? capture,
  String groupWord = 'מכבים',
  double fontScale = 1.0,
  DateTime Function()? clock,
  Future<void> Function(GameState state)? prepare,
  Size logicalSize = const Size(432, 960),
}) async {
  tester.view.devicePixelRatio = 2.5;
  tester.view.physicalSize = logicalSize * 2.5;
  addTearDown(tester.view.reset);

  late GameState state;
  await tester.runAsync(() async {
    state = await GameState.load(photoStore: tempPhotoStore(), clock: clock);
    await state.setFontScale(fontScale);
    state.unlockAdmin(GameState.adminPin);
    // station == null leaves the game un-started (Start Scan screen).
    if (station != null) {
      await state.startGame(
        startStation: 4,
        groupWord: groupWord,
        apiKey: 'KEY',
      );
    }
    if (station != null) await state.adminJumpToStation(station);
    if (!keepAdmin) state.lockAdmin();
    await prepare?.call(state);
  });
  final stub = gemini ?? GeminiStub([verdictPass]);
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

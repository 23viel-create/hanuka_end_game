// Visual-QA screenshots of every screen, following Group 1's route:
//   START|4|חנוכה → Ready → 4 → 1 → 2 → 7 → 3 → 6 → 5 → Run to guide
//   → Victory (with transition screens between stations)
//
// Generate (writes PNGs to <project>/screenshots/):
//   flutter test --update-goldens test/screenshots_test.dart
//
// A plain `flutter test` skips these tests: the PNGs are review artifacts,
// not pixel baselines, and depend on the fonts installed on the machine.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/data/station7_questions.dart';
import 'package:hanukkah_hunt/main.dart';
import 'package:hanukkah_hunt/screens/stations/station_1_screen.dart';
import 'package:hanukkah_hunt/services/station_services.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:hanukkah_hunt/widgets/fireworks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

const _viewport = Size(390, 844);
const _dpr = 2.0;

/// Only run when regenerating goldens (`--update-goldens`).
final bool _skip = !autoUpdateGoldenFiles;

// Hebrew-capable fonts (Liberation Sans = Arial metrics, includes Hebrew).
const _fontRegular =
    '/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf';
const _fontBold =
    '/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf';
const _iconsFont =
    'bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    loader.addFont(
      Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
    );
  }
  await loader.load();
}

/// Finds the Material Icons font in the Flutter SDK running this test by
/// walking up from the test runner binary (inside the SDK's bin/cache).
String _materialIconsPath() {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && File('$root/$_iconsFont').existsSync()) {
    return '$root/$_iconsFont';
  }
  var dir = File(Platform.resolvedExecutable).parent;
  while (dir.parent.path != dir.path) {
    final candidate = File('${dir.path}/$_iconsFont');
    if (candidate.existsSync()) return candidate.path;
    dir = dir.parent;
  }
  throw StateError('MaterialIcons font not found in the Flutter SDK');
}

void main() {
  setUpAll(() async {
    if (_skip) return;
    for (final path in [_fontRegular, _fontBold]) {
      if (!File(path).existsSync()) {
        throw StateError('Hebrew font missing: $path');
      }
    }
    // 'Roboto' is the theme's text family; styles without an explicit family
    // fall back to the test engine's default ('FlutterTest'), so both are
    // mapped to the real Hebrew font instead of block glyphs.
    for (final family in ['Roboto', 'FlutterTest', 'Ahem']) {
      await _loadFont(family, [_fontRegular, _fontBold]);
    }
    await _loadFont('MaterialIcons', [_materialIconsPath()]);
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Starts the app as Group 1 and jumps to [station] (null = not started).
  Future<GameState> pumpGroup1(
    WidgetTester tester, {
    int? station,
    bool ready = false,
    bool finished = false,
    bool fireworks = false,
    Future<void> Function(GameState state)? prepare,
    List<ImageProvider> Function(GameState state)? preload,
  }) async {
    // Fixed race clock so the timers in the screenshots are realistic.
    var now = DateTime(2026, 12, 14, 17, 0, 0);
    DateTime clock() => now;
    tester.view.devicePixelRatio = _dpr;
    tester.view.physicalSize = _viewport * _dpr;
    addTearDown(tester.view.reset);

    late GameState state;
    await tester.runAsync(() async {
      state = await GameState.load(photoStore: tempPhotoStore(), clock: clock);
      await state.setFontScale(1.0);
      if (station != null || finished || ready) {
        await state.startGame(
          startStation: 4,
          groupWord: 'חנוכה',
          apiKey: 'AIza-demo-key',
        );
        expect(state.route, [4, 1, 2, 7, 3, 6, 5]);
        state.unlockAdmin(GameState.adminPin);
        if (finished) {
          // A real finish: race on Station 5 → run to guide → guide pass.
          await state.adminJumpToStation(GameState.finalStation);
          now = now.add(const Duration(minutes: 38, seconds: 42));
          await state.completeCurrentStation();
          await state.applyGuidePass();
        } else if (station != null) {
          await state.adminJumpToStation(station);
          // Mid-race: about 12 minutes per completed step.
          now = now.add(
            Duration(minutes: 12 * state.currentStepIndex, seconds: 27),
          );
        }
        state.lockAdmin();
      }
      await prepare?.call(state);
    });

    // File images must be decoded in the real (not fake-async) zone before
    // the app builds, or their I/O never completes under the test clock.
    final toPreload = preload?.call(state) ?? const [];
    if (toPreload.isNotEmpty) {
      await tester.pumpWidget(const SizedBox());
      final context = tester.element(find.byType(SizedBox));
      await tester.runAsync(() async {
        for (final provider in toPreload) {
          await precacheImage(provider, context);
        }
      });
    }

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GameState>.value(value: state),
          Provider<StationServices?>.value(
            value: StationServices(
              gemini: GeminiStub([verdictPass]).create,
              capture: FakeCapture.new,
            ),
          ),
        ],
        child: const HanukkahHuntApp(),
      ),
    );
    if (fireworks) {
      // Looping animation: never settles, so pump to a lively frame instead.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 650));
    } else {
      await tester.pumpAndSettle();
    }
    return state;
  }

  /// Decodes every visible image for real (asset / file / memory), then
  /// captures the whole screen.
  Future<void> shot(
    WidgetTester tester,
    String name, {
    bool settle = true,
  }) async {
    final images = find.byType(Image, skipOffstage: false).evaluate().toList();
    await tester.runAsync(() async {
      for (final element in images) {
        // Bounded so an image that can't load never hangs the run.
        await precacheImage(
          (element.widget as Image).image,
          element,
        ).timeout(const Duration(seconds: 5), onTimeout: () {});
      }
    });
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/$name.png'),
    );
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> scrollBy(WidgetTester tester, double dy) async {
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(
      (position.pixels + dy).clamp(0.0, position.maxScrollExtent),
    );
    await tester.pumpAndSettle();
  }

  /// Taps an option of the current Station 7 question without settling
  /// (the question timer is running).
  Future<void> answerQuiz(WidgetTester tester, {required bool correct}) async {
    final q = station7Questions.firstWhere(
      (q) => find.text(q.question).evaluate().isNotEmpty,
    );
    final i = correct ? q.correctIndex : (q.correctIndex + 1) % 4;
    await tester.tap(find.byKey(ValueKey('option-$i')));
    await tester.pump();
  }

  Future<void> startQuiz(WidgetTester tester) async {
    final start = find.text('התחל שאלות');
    await tester.ensureVisible(start);
    await tester.pump();
    await tester.tap(start);
    await tester.pump();
  }

  testWidgets('01 start scan', skip: _skip, (tester) async {
    await pumpGroup1(tester);
    await shot(tester, '01_start_scan');
  });

  testWidgets('02 ready', skip: _skip, (tester) async {
    await pumpGroup1(tester, ready: true);
    await shot(tester, '02_ready_screen');
  });

  testWidgets('03 + 04 station 4 and its transition', skip: _skip, (
    tester,
  ) async {
    final state = await pumpGroup1(tester, station: 4);
    await shot(tester, '03_station_4_sushi');
    await tester.runAsync(state.completeCurrentStation);
    await tester.pumpAndSettle();
    await shot(tester, '04_transition_after_station_4');
  });

  testWidgets('05 station 1 with progress', skip: _skip, (tester) async {
    // A real photo for the thumbnails: the quiz image, as a stand-in.
    final photo = File('assets/images/hanukkah_quiz.jpg').readAsBytesSync();
    await pumpGroup1(
      tester,
      station: 1,
      prepare: (s) async {
        for (final (letter, word) in [('ח', 'חנוכייה'), ('נ', 'נר')]) {
          final path = await s.photoStore.save(letter, photo);
          await s.setStation1Photo(letter, path);
          await s.setStation1Word(letter, word);
          await s.setStation1Status(letter, Station1Screen.statusPassed);
        }
      },
      preload: (s) => [
        for (final path in s.station1Photos.values) FileImage(File(path)),
      ],
    );
    // Show the letter slots (progress state) rather than only the
    // instructions card.
    await scrollBy(tester, 215);
    await shot(tester, '05_station_1_letters');
  });

  testWidgets('06 station 2', skip: _skip, (tester) async {
    await pumpGroup1(tester, station: 2);
    await shot(tester, '06_station_2_dreidels');
  });

  testWidgets('07 + 08 station 7 phases and feedback', skip: _skip, (
    tester,
  ) async {
    await pumpGroup1(tester, station: 7);
    await shot(tester, '07_station_7_phase_a_image');

    await startQuiz(tester);
    // 3 seconds into the 10-second timer (don't settle: the timer runs).
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('שאלה 1 מתוך 3'), findsOneWidget);
    await shot(tester, '08_station_7_phase_b_quiz', settle: false);

    await answerQuiz(tester, correct: true);
    await tester.pump(const Duration(milliseconds: 200));
    await shot(tester, '08b_station_7_correct_green', settle: false);

    await tester.pump(const Duration(milliseconds: 600)); // next question
    await tester.pump(const Duration(seconds: 2));
    await answerQuiz(tester, correct: false);
    await shot(tester, '08c_station_7_wrong_red', settle: false);

    // Back to the image, start again and let the timer run out.
    await tester.tap(find.text('חזור לתמונה'));
    await tester.pump();
    await startQuiz(tester);
    await tester.pump(const Duration(seconds: 11));
    await tester.pump();
    await shot(tester, '08d_station_7_timeout', settle: false);
  });

  testWidgets('09 station 3', skip: _skip, (tester) async {
    await pumpGroup1(tester, station: 3);
    await shot(tester, '09_station_3_cups');
  });

  testWidgets('10 + 11 station 6 and the final-leg transition', skip: _skip, (
    tester,
  ) async {
    final state = await pumpGroup1(tester, station: 6);
    await shot(tester, '10_station_6_candle');
    await tester.runAsync(state.completeCurrentStation);
    await tester.pumpAndSettle();
    await shot(tester, '11_transition_to_final');
  });

  testWidgets('12 station 5 final', skip: _skip, (tester) async {
    await pumpGroup1(tester, station: 5);
    await shot(tester, '12_station_5_final_riddle');

    // Extra: the lower part of the page with the word typed in.
    await tester.scrollUntilVisible(
      find.text('סרוק את הברקוד'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextField), 'חנוכה');
    // No "done" action: submitting the right word would open the scanner.
    await tester.pumpAndSettle();
    await scrollBy(tester, 10000);
    await shot(tester, '12b_station_5_word_input');
  });

  testWidgets('13 run to guide', skip: _skip, (tester) async {
    final state = await pumpGroup1(tester, station: 5);
    await tester.runAsync(state.completeCurrentStation);
    await tester.pumpAndSettle();
    await shot(tester, '13_run_to_guide');
  });

  testWidgets('14 victory with fireworks', skip: _skip, (tester) async {
    Fireworks.enabled = true;
    addTearDown(() => Fireworks.enabled = false);
    await pumpGroup1(tester, finished: true, fireworks: true);
    expect(find.text('38:42'), findsOneWidget);
    await shot(tester, '14_victory', settle: false);
  });

  testWidgets('15 + 16 settings', skip: _skip, (tester) async {
    await pumpGroup1(tester, station: 4);
    await tapAndSettle(tester, find.byTooltip('הגדרות'));
    await shot(tester, '15_settings_locked');

    // Unlock Admin Mode through the PIN dialog.
    await tapAndSettle(tester, find.text('מצב מנהל'));
    await tester.enterText(find.byType(TextField), GameState.adminPin);
    await tapAndSettle(tester, find.text('כניסה'));
    expect(find.text('קפיצה לתחנה'), findsOneWidget);
    await shot(tester, '16_settings_admin_unlocked');

    // Extras: the rest of the (long) admin panel.
    await scrollBy(tester, 700);
    await shot(tester, '16b_settings_admin_jump_controls');
    await scrollBy(tester, 700);
    await shot(tester, '16c_settings_admin_team_reset');
  });
}

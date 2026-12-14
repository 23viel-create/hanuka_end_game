import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/data/station7_questions.dart';
import 'package:hanukkah_hunt/services/feedback_service.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:hanukkah_hunt/widgets/race_timer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'feedback_recorder.dart';
import 'helpers.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    feedbackRecorder.cues.clear();
    feedbackRecorder.unlocks = 0;
  });

  group('race clock (web regression)', () {
    test('no 32+ bit shifts in lib/ (JS shifts are 32-bit: 1 << 52 == 0)', () {
      final shift = RegExp(r'<<\s*(3[2-9]|[4-9]\d|\d{3,})');
      final offenders = <String>[];
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final code = lines[i].split('//').first;
          if (shift.hasMatch(code)) offenders.add('${f.path}:${i + 1}');
        }
      }
      expect(offenders, isEmpty);
    });

    test('long races are not capped (17:28 was the web 1<<20 cap)', () async {
      var now = DateTime(2026, 12, 14, 17);
      final s = await GameState.load(clock: () => now);
      await s.startGame(startStation: 4, groupWord: 'חנוכה', apiKey: 'k');
      await s.startRace();
      now = now.add(const Duration(minutes: 25, seconds: 3));
      expect(s.raceElapsed, const Duration(minutes: 25, seconds: 3));
      now = now.add(const Duration(hours: 1));
      expect(formatRaceTime(s.raceElapsed!), '01:25:03');

      // The frozen final time is not capped either.
      s.unlockAdmin(GameState.adminPin);
      await s.adminShowRunToGuide();
      await s.finishRace();
      expect(s.raceElapsed, const Duration(hours: 1, minutes: 25, seconds: 3));
    });

    testWidgets('header clock ticks every second', (tester) async {
      var now = DateTime(2026, 12, 14, 17);
      await pumpAt(tester, station: 2, clock: () => now);
      String shown() => tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('race-timer')),
              matching: find.byType(Text),
            ),
          )
          .data!;
      final first = shown();
      for (var i = 1; i <= 3; i++) {
        now = now.add(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        expect(shown(), isNot(first));
      }
      now = now.add(const Duration(minutes: 30));
      await tester.pump(const Duration(seconds: 1));
      expect(shown(), startsWith('30:') /* ~30 minutes after start */);
    });
  });

  group('feedback cues', () {
    testWidgets('any tap unlocks audio (pointer-up = user gesture)', (
      tester,
    ) async {
      await pumpAt(tester, station: null);
      await tester.tap(find.text('סריקת קוד התחלה').hitTestable());
      await tester.pump();
      expect(feedbackRecorder.unlocks, greaterThanOrEqualTo(1));
      // Close the scanner that the tap opened.
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
    });

    Future<void> startQuiz(WidgetTester tester) async {
      final start = find.text('התחל שאלות');
      await tester.ensureVisible(start);
      await tester.pump();
      await tester.tap(start);
      await tester.pump();
    }

    Future<void> answer(WidgetTester tester, {required bool correct}) async {
      final q = station7Questions.firstWhere(
        (q) => find.text(q.question).evaluate().isNotEmpty,
      );
      final i = correct ? q.correctIndex : (q.correctIndex + 1) % 4;
      await tester.tap(find.byKey(ValueKey('option-$i')));
      await tester.pump();
    }

    testWidgets('station 7: correct → success, wrong → error', (tester) async {
      await pumpAt(tester, station: 7);
      await startQuiz(tester);
      await answer(tester, correct: true);
      expect(feedbackRecorder.cues, [FeedbackCue.success]);
      await tester.pump(const Duration(milliseconds: 750));
      await answer(tester, correct: false);
      expect(feedbackRecorder.cues, [FeedbackCue.success, FeedbackCue.error]);
    });

    testWidgets('station 7: timeout → error', (tester) async {
      await pumpAt(tester, station: 7);
      await startQuiz(tester);
      await tester.pump(const Duration(seconds: 11));
      expect(feedbackRecorder.cues, [FeedbackCue.error]);
    });

    testWidgets('transition → success, victory → fanfare', (tester) async {
      final state = await pumpAt(tester, station: 2, keepAdmin: true);
      await tester.runAsync(state.completeCurrentStation);
      await tester.pumpAndSettle();
      expect(feedbackRecorder.cues, contains(FeedbackCue.success));
      await tester.runAsync(state.adminFinishGame);
      await tester.pumpAndSettle();
      expect(feedbackRecorder.cues.last, FeedbackCue.victory);
    });
  });
}

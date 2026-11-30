import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/screens/run_to_guide_screen.dart';
import 'package:hanukkah_hunt/screens/station_transition_screen.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:hanukkah_hunt/widgets/race_timer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<void> tapIt(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

String timerText(WidgetTester tester, String key) => (tester.widget<Text>(
  find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Text)),
)).data!;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('formatRaceTime', () {
    expect(formatRaceTime(Duration.zero), '00:00');
    expect(formatRaceTime(const Duration(minutes: 7, seconds: 5)), '07:05');
    expect(formatRaceTime(const Duration(minutes: 59, seconds: 59)), '59:59');
    expect(
      formatRaceTime(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '01:02:03',
    );
    expect(formatRaceTime(const Duration(seconds: -5)), '00:00');
  });

  testWidgets('Ready screen → "התחל מרוץ!" starts the clock', (tester) async {
    var now = DateTime(2026, 12, 14, 17);
    final state = await pumpAt(tester, station: null, clock: () => now);
    await tester.runAsync(
      () => state.startGame(startStation: 4, groupWord: 'חנוכה', apiKey: 'k'),
    );
    await tester.pumpAndSettle();

    // START no longer jumps into the first station.
    expect(state.phase, GamePhase.ready);
    expect(find.text('ברוכים הבאים למרוץ החנוכה!'), findsOneWidget);
    expect(
      find.text('תחנה 4 – חנוכייה עם מקלות סושי'),
      findsOneWidget,
      reason: 'first physical station',
    );
    expect(find.text('איך משחקים'), findsOneWidget);
    expect(state.raceStartTimeMs, isNull);

    await tapIt(tester, find.text('התחל מרוץ!'));
    expect(state.phase, GamePhase.station);
    expect(state.currentStation, 4);
    expect(state.raceStartTimeMs, now.millisecondsSinceEpoch);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('raceStartTimeMs'), now.millisecondsSinceEpoch);

    // Header: step + live clock.
    expect(find.text('שלב 1 מתוך 7'), findsOneWidget);
    expect(timerText(tester, 'race-timer'), '00:00');
    now = now.add(const Duration(minutes: 3, seconds: 41));
    await tester.pump(const Duration(seconds: 1));
    expect(timerText(tester, 'race-timer'), '03:41');
  });

  testWidgets('after the 6th station: go to the central guide', (tester) async {
    final state = await pumpAt(tester, station: 6); // route 4,1,2,7,3,6,5
    expect(state.currentStepIndex, 5);
    await tester.runAsync(state.completeCurrentStation);
    await tester.pumpAndSettle();
    expect(state.phase, GamePhase.transition);
    expect(find.text(StationTransitionScreen.finalLegMessage), findsOneWidget);
    await tapIt(tester, find.text('המשך לתחנה הבאה'));
    expect(state.currentStation, 5);
  });

  testWidgets('Run to guide: clock keeps running until the guide pass', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 14, 17);
    final state = await pumpAt(
      tester,
      station: 5,
      clock: () => now,
      keepAdmin: true,
    );
    now = now.add(const Duration(minutes: 41, seconds: 9));
    await tester.runAsync(state.completeCurrentStation);
    await tester.pumpAndSettle();

    expect(state.phase, GamePhase.runToGuide);
    expect(find.text(RunToGuideScreen.headline), findsOneWidget);
    expect(timerText(tester, 'run-to-guide-timer'), '41:09');
    now = now.add(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 1));
    expect(timerText(tester, 'run-to-guide-timer'), '41:39');
    expect(state.isFinished, isFalse);

    // Admin: the scan button also offers "Simulate Guide Pass".
    await tapIt(tester, find.text('סריקת מדריך לעצירת הטיימר'));
    await tapIt(tester, find.text('סימולציית מעבר מדריך (מנהל)'));

    expect(state.phase, GamePhase.victory);
    expect(find.text('הצלחתם את כל המירוץ!'), findsOneWidget);
    expect(find.text('41:39'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('raceEndTimeMs'), now.millisecondsSinceEpoch);
    expect(prefs.getInt('raceElapsedMs'), 2499000);

    // Frozen: time passing doesn't change the official result.
    now = now.add(const Duration(hours: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('41:39'), findsOneWidget);
    expect(find.byTooltip('הגדרות'), findsOneWidget);
  });

  testWidgets('a guide pass on the ready screen does nothing', (tester) async {
    final state = await pumpAt(tester, station: null, keepAdmin: true);
    await tester.runAsync(
      () => state.startGame(startStation: 2, groupWord: 'מכבים', apiKey: 'k'),
    );
    await tester.pumpAndSettle();
    expect(state.guidePassApplies, isFalse);
    await tester.runAsync(state.applyGuidePass);
    expect(state.phase, GamePhase.ready);
  });
}

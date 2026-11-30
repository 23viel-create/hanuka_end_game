import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/main.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<GameState> _pumpApp(WidgetTester tester) async {
  late GameState state;
  await tester.runAsync(() async => state = await GameState.load());
  await tester.pumpWidget(
    ChangeNotifierProvider<GameState>.value(
      value: state,
      child: const HanukkahHuntApp(),
    ),
  );
  await tester.pumpAndSettle();
  return state;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('start screen is RTL Hebrew; admin can jump to a station', (
    tester,
  ) async {
    final state = await _pumpApp(tester);
    expect(find.text('סריקת קוד התחלה'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('סריקת קוד התחלה'))),
      TextDirection.rtl,
    );

    await tester.tap(find.byTooltip('הגדרות'));
    await tester.pumpAndSettle();
    expect(find.text('גודל גופן'), findsOneWidget);

    await tester.tap(find.text('מצב מנהל'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '643216');
    await tester.tap(find.text('כניסה'));
    await tester.pumpAndSettle();
    expect(state.adminMode, isTrue);

    final chip = find.widgetWithText(ChoiceChip, 'תחנה 3');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();

    expect(state.currentStation, 3);
    expect(find.text('שלב 1 מתוך 7'), findsOneWidget);
    expect(find.text('אישור מדריך (סריקת QR)'), findsOneWidget);

    // Admin mode: the guide-pass button offers a simulation, which leads to
    // the Transition screen first.
    await tester.tap(find.text('אישור מדריך (סריקת QR)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('סימולציית מעבר מדריך (מנהל)'));
    await tester.pumpAndSettle();
    expect(state.phase, GamePhase.transition);
    // route from 3: [3, 6, 4, 1, 2, 7, 5]
    expect(
      find.text(
        'היעד הבא שלכם: תחנה 6 – נר קשור בתוך בקבוק — גשו לתחנה הפיזית!',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('המשך לתחנה הבאה'));
    await tester.pumpAndSettle();
    expect(state.currentStepIndex, 1);
    expect(state.currentStation, 6);
    expect(find.text('שלב 2 מתוך 7'), findsOneWidget);
  });

  testWidgets('restored finished state opens victory; font scale applies', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'startStation': 4,
      'groupWord': 'מכבים',
      'currentStepIndex': 6,
      'stationCompleted': true,
      'isFinished': true,
      'raceStartTimeMs': 0,
      'raceEndTimeMs': 1234000,
      'raceElapsedMs': 1234000,
      'fontScale': 1.5,
    });
    await _pumpApp(tester);
    expect(find.text('הצלחתם את כל המירוץ!'), findsOneWidget);
    expect(find.text('מכבים'), findsOneWidget);
    expect(find.text('20:34'), findsOneWidget); // frozen final time
    final ctx = tester.element(find.text('הצלחתם את כל המירוץ!'));
    expect(MediaQuery.textScalerOf(ctx).scale(10), 15);
  });
}

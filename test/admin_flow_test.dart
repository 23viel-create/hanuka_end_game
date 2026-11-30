// Drives Admin Mode purely through the UI, as a tester on site would.
import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/models/station_info.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<void> tapIt(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder appBarTitle(String title) =>
    find.descendant(of: find.byType(AppBar), matching: find.text(title));

Future<void> openSettings(WidgetTester tester) =>
    tapIt(tester, find.byTooltip('הגדרות'));

Future<void> unlock(WidgetTester tester, String pin) async {
  await tapIt(tester, find.text('מצב מנהל'));
  await tester.enterText(find.byType(TextField), pin);
  await tapIt(tester, find.text('כניסה'));
}

Future<void> pickDropdown(
  WidgetTester tester,
  String current,
  String next,
) async {
  await tapIt(tester, find.text(current).last);
  await tester.tap(find.text(next).last);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('wrong PIN is rejected', (tester) async {
    final state = await pumpAt(tester, station: null);
    await openSettings(tester);
    await unlock(tester, '111111');
    expect(state.adminMode, isFalse);
    expect(find.text('קוד שגוי'), findsOneWidget);
  });

  testWidgets('manual config → every station → guide pass → reset', (
    tester,
  ) async {
    final state = await pumpAt(tester, station: null);

    // Manual Start Config without any QR code.
    await openSettings(tester);
    await unlock(tester, GameState.adminPin);
    expect(state.adminMode, isTrue);
    await pickDropdown(tester, 'אתגר מקלות הסושי (4)', 'אתגר הסביבונים (2)');
    await pickDropdown(tester, 'חנוכה', 'שלהבת');
    await tester.enterText(
      find.widgetWithText(TextField, 'מפתח Gemini API'),
      'AIza-test',
    );
    await tapIt(tester, find.text('התחלת משחק עם נתונים אלה'));
    expect(state.startStation, 2);
    expect(state.groupWord, 'שלהבת');
    expect(state.apiKey, 'AIza-test');
    expect(state.route, [2, 7, 3, 6, 4, 1, 5]);
    // A new team lands on the pre-race Ready screen.
    expect(state.phase, GamePhase.ready);
    expect(find.text('אתגר הסביבונים'), findsOneWidget);
    await tapIt(tester, find.text('התחל מרוץ!'));
    expect(appBarTitle('אתגר הסביבונים'), findsOneWidget); // first station

    // Jump to every station via the admin chips.
    for (final id in [1, 2, 3, 4, 5, 6, 7]) {
      await openSettings(tester);
      final step = state.route.indexOf(id);
      // Admin chips show the number: "אתגר מקלות הסושי (4)  ·  1".
      await tapIt(
        tester,
        find.text('${StationInfo.of(id).adminLabel}  ·  ${step + 1}'),
      );
      expect(state.currentStation, id, reason: 'jump to $id');
      // Players see only the catchy name, never "תחנה <n>".
      expect(appBarTitle(StationInfo.of(id).title), findsOneWidget);
      expect(find.textContaining(RegExp(r'תחנה \d')), findsNothing);
      expect(find.text('אישור מדריך (סריקת QR)'), findsOneWidget);
    }

    // Simulate Guide Pass from the admin panel (on station 7, step 2).
    await openSettings(tester);
    await tapIt(tester, find.text('באנו חושך לגרש (7)  ·  2'));
    await openSettings(tester);
    await tapIt(tester, find.text('סימולציית אישור מדריך'));
    expect(state.phase, GamePhase.transition);
    await tapIt(tester, find.text('המשך לתחנה הבאה'));
    expect(state.currentStation, 3);

    // ...and from the station's own guide button.
    await tapIt(tester, find.text('אישור מדריך (סריקת QR)'));
    await tapIt(tester, find.text('סימולציית מעבר מדריך (מנהל)'));
    await tapIt(tester, find.text('המשך לתחנה הבאה'));
    expect(state.currentStation, 6);

    // Ready / Run-to-guide / Victory shortcuts.
    await openSettings(tester);
    await tapIt(tester, find.text('מסך "מוכנים"'));
    expect(find.text('התחל מרוץ!'), findsOneWidget);
    expect(state.raceStartTimeMs, isNull);

    await openSettings(tester);
    await tapIt(tester, find.text('רוצו למדריך'));
    expect(find.text('סריקת מדריך לעצירת הטיימר'), findsOneWidget);
    expect(state.raceStarted, isTrue);

    // Simulate Guide Pass on Run-to-guide stops the clock → Victory.
    await openSettings(tester);
    await tapIt(tester, find.text('סימולציית אישור מדריך'));
    expect(find.text('הצלחתם את כל המירוץ!'), findsOneWidget);

    await openSettings(tester);
    await tapIt(tester, find.text('מסך ניצחון'));
    expect(find.text('הצלחתם את כל המירוץ!'), findsOneWidget);
    await openSettings(tester);
    await tapIt(tester, find.text('מסך פתיחה'));
    expect(find.text('סריקת קוד התחלה'), findsOneWidget);
    expect(state.apiKey, 'AIza-test'); // kept for Manual Start Config

    // Reset Progress clears everything (incl. the race clock) and stays on
    // the Start screen. Finish a race first so there is a clock to clear.
    await openSettings(tester);
    await tapIt(tester, find.text('מסך ניצחון'));
    final prefsBefore = await SharedPreferences.getInstance();
    expect(prefsBefore.getInt('raceStartTimeMs'), isNotNull);
    expect(prefsBefore.getInt('raceEndTimeMs'), isNotNull);
    await openSettings(tester);
    await tapIt(tester, find.text('איפוס התקדמות'));
    await tapIt(tester, find.widgetWithText(FilledButton, 'אישור'));
    expect(find.text('סריקת קוד התחלה'), findsOneWidget);
    expect(state.hasStarted, isFalse);
    expect(state.apiKey, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('startStation'), isNull);
    expect(prefs.getString('apiKey'), isNull);
    expect(prefs.getInt('raceStartTimeMs'), isNull);
    expect(prefs.getInt('raceEndTimeMs'), isNull);
    expect(prefs.getInt('raceElapsedMs'), isNull);
    expect(state.raceElapsed, isNull);
  });
}

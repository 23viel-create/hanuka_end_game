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
    await pickDropdown(tester, 'תחנה 4', 'תחנה 2');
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
    expect(find.text('תחנה 2'), findsOneWidget); // back on the station

    // Jump to every station via the admin chips.
    for (final id in [1, 2, 3, 4, 5, 6, 7]) {
      await openSettings(tester);
      final step = state.route.indexOf(id);
      await tapIt(tester, find.text('תחנה $id  ·  ${step + 1}'));
      expect(state.currentStation, id, reason: 'jump to $id');
      expect(find.text(StationInfo.of(id).label), findsOneWidget);
      expect(find.text('אישור מדריך (סריקת QR)'), findsOneWidget);
    }

    // Simulate Guide Pass from the admin panel (on station 7, step 2).
    await openSettings(tester);
    await tapIt(tester, find.text('תחנה 7  ·  2'));
    await openSettings(tester);
    await tapIt(tester, find.text('סימולציית אישור מדריך'));
    expect(state.currentStation, 3);

    // ...and from the station's own guide button.
    await tapIt(tester, find.text('אישור מדריך (סריקת QR)'));
    await tapIt(tester, find.text('סימולציית מעבר מדריך (מנהל)'));
    expect(state.currentStation, 6);

    // Victory and Start screen shortcuts.
    await openSettings(tester);
    await tapIt(tester, find.text('מסך ניצחון'));
    expect(find.text('כל הכבוד!'), findsOneWidget);
    await openSettings(tester);
    await tapIt(tester, find.text('מסך פתיחה'));
    expect(find.text('סריקת קוד התחלה'), findsOneWidget);
    expect(state.apiKey, 'AIza-test'); // kept for Manual Start Config

    // Reset Progress clears everything and stays on the Start screen.
    await openSettings(tester);
    await tapIt(tester, find.text('איפוס התקדמות'));
    await tapIt(tester, find.widgetWithText(FilledButton, 'אישור'));
    expect(find.text('סריקת קוד התחלה'), findsOneWidget);
    expect(state.hasStarted, isFalse);
    expect(state.apiKey, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('startStation'), isNull);
    expect(prefs.getString('apiKey'), isNull);
  });
}

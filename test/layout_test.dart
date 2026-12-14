// Renders every screen/state on a small phone at the maximum font scale.
// Any RenderFlex overflow or layout exception fails the test.
import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

const _smallPhone = Size(360, 640);

/// Scrolls every scrollable to its end so lazily-built children are laid out.
Future<void> scrollThrough(WidgetTester tester) async {
  // The first Scrollable is the page list; re-query each step because
  // nested scrollables (text fields) are created/disposed while scrolling.
  ScrollPosition position() =>
      tester.state<ScrollableState>(find.byType(Scrollable).first).position;
  while (position().pixels < position().maxScrollExtent) {
    final p = position();
    p.jumpTo((p.pixels + 200).clamp(0.0, p.maxScrollExtent));
    await tester.pump();
  }
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final scale in [GameState.maxFontScale, 1.0]) {
    group('fontScale $scale on 360x640', () {
      Future<GameState> pump(
        WidgetTester tester,
        int? station, {
        GeminiStub? gemini,
        bool keepAdmin = false,
      }) => pumpAt(
        tester,
        station: station,
        fontScale: scale,
        logicalSize: _smallPhone,
        gemini: gemini,
        keepAdmin: keepAdmin,
      );

      testWidgets('start screen', (tester) async {
        await pump(tester, null);
        await scrollThrough(tester);
        expect(find.text('סריקת קוד התחלה'), findsOneWidget);
      });

      testWidgets('settings with admin panel', (tester) async {
        final state = await pump(tester, 3, keepAdmin: true);
        await tap(tester, find.byTooltip('הגדרות'));
        await scrollThrough(tester);
        expect(state.adminMode, isTrue);
        expect(find.text('איפוס התקדמות'), findsOneWidget);
      });

      testWidgets('victory', (tester) async {
        final state = await pump(tester, 5, keepAdmin: true);
        await tester.runAsync(state.adminFinishGame);
        await tester.pumpAndSettle();
        await scrollThrough(tester);
        expect(find.text('הצלחתם את כל המירוץ!'), findsOneWidget);
      });

      testWidgets('ready screen', (tester) async {
        final state = await pump(tester, 4, keepAdmin: true);
        await tester.runAsync(state.adminShowReady);
        await tester.pumpAndSettle();
        await scrollThrough(tester);
        expect(find.text('התחל מרוץ!'), findsOneWidget);
      });

      testWidgets('transition screen (final leg message)', (tester) async {
        final state = await pump(tester, 6);
        await tester.runAsync(state.completeCurrentStation);
        await tester.pumpAndSettle();
        await scrollThrough(tester);
        expect(find.text('המשך לתחנה הבאה'), findsOneWidget);
      });

      testWidgets('run to guide screen', (tester) async {
        final state = await pump(tester, 5, keepAdmin: true);
        await tester.runAsync(state.adminShowRunToGuide);
        await tester.pumpAndSettle();
        await scrollThrough(tester);
        expect(find.text('סריקת מדריך לעצירת הטיימר'), findsOneWidget);
      });

      testWidgets('station 1 with a failed slot', (tester) async {
        await pump(tester, 1, gemini: GeminiStub([verdictFail]));
        while (find.text('צילום').evaluate().isEmpty) {
          await tester.drag(find.byType(ListView), const Offset(0, -200));
          await tester.pump();
        }
        await tap(tester, find.text('צילום').first);
        await tester.enterText(find.byType(TextField).first, 'חלון');
        await tap(tester, find.text('בדיקה').first);
        await scrollThrough(tester);
      });

      for (final id in [2, 3, 4, 6]) {
        testWidgets('station $id failure panel', (tester) async {
          await pump(tester, id, gemini: GeminiStub([verdictFail]));
          await scrollThrough(tester);
          await tap(tester, find.text('צלמו תמונה'));
          await scrollThrough(tester);
          expect(find.text('נסה שוב'), findsOneWidget);
          expect(find.text('אישור מדריך (סריקת QR)'), findsOneWidget);
        });
      }

      testWidgets('station 5 with error', (tester) async {
        await pump(tester, 5);
        await tester.scrollUntilVisible(find.byType(TextField), 200);
        await tester.enterText(find.byType(TextField), 'שגוי');
        await tap(tester, find.text('סרוק את הברקוד'));
        await scrollThrough(tester);
      });

      testWidgets('station 7 phase A and B', (tester) async {
        await pump(tester, 7);
        // Phase A image: full width, contain (no cropping).
        // It's the first thing in Phase A: fully on screen without any
        // scrolling, even at font scale 1.5, and above the instructions.
        final imageFinder = find.byKey(const ValueKey('station7-image'));
        expect(imageFinder, findsOneWidget);
        final rect = tester.getRect(imageFinder);
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(_smallPhone.height));
        expect(
          rect.bottom,
          lessThanOrEqualTo(
            tester
                .getRect(
                  find.descendant(
                    of: find.byType(Card),
                    matching: find.text('באנו חושך לגרש'),
                  ),
                )
                .top,
          ),
        );
        final image = tester.widget<Image>(
          find.descendant(of: imageFinder, matching: find.byType(Image)),
        );
        expect(image.fit, BoxFit.contain);
        expect(
          tester.getSize(find.byKey(const ValueKey('station7-image'))).width,
          _smallPhone.width,
        );
        await scrollThrough(tester);
        final start = find.text('התחל שאלות');
        await tester.ensureVisible(start);
        await tester.pump();
        await tester.tap(start);
        await tester.pump();
        expect(find.text('שאלה 1 מתוך 3'), findsOneWidget);
        await scrollThrough(tester);
      });
    });
  }
}

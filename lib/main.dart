import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'screens/home_router.dart';
import 'state/game_state.dart';
import 'theme.dart';
import 'services/feedback_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final gameState = await GameState.load();
  runApp(
    ChangeNotifierProvider<GameState>.value(
      value: gameState,
      child: const HanukkahHuntApp(),
    ),
  );
}

class HanukkahHuntApp extends StatelessWidget {
  const HanukkahHuntApp({super.key});

  @override
  Widget build(BuildContext context) {
    final fontScale = context.select<GameState, double>((s) => s.fontScale);
    return MaterialApp(
      title: 'מסע חנוכה',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: const Locale('he'),
      supportedLocales: const [Locale('he')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Force RTL and apply the user's font scale to every route,
      // including dialogs and pushed screens.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        // Any tap (pointer-up = a real user gesture for the browser)
        // unlocks web audio, so later sounds are allowed to play.
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerUp: (_) => FeedbackService.unlock(),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(fontScale)),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
      home: const HomeRouter(),
    );
  }
}

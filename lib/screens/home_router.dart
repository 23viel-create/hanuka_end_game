import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/game_state.dart';
import 'ready_screen.dart';
import 'run_to_guide_screen.dart';
import 'start_scan_screen.dart';
import 'station_transition_screen.dart';
import 'stations/station_screens.dart';
import 'victory_screen.dart';

/// Declarative root: picks the screen purely from [GameState], so restoring
/// persisted progress or an admin jump always lands on the right screen.
class HomeRouter extends StatelessWidget {
  const HomeRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();

    final (Widget screen, String key) = switch (state.phase) {
      GamePhase.notStarted => (const StartScanScreen(), 'start'),
      GamePhase.ready => (const ReadyScreen(), 'ready'),
      GamePhase.station => (
        stationScreenFor(state.currentStation!),
        'station-${state.currentStation}-${state.currentStepIndex}',
      ),
      // Fixed values, so the fading-out screen keeps its own text.
      GamePhase.transition => (
        StationTransitionScreen(
          completedStation: state.currentStation,
          nextStation: state.nextStation,
        ),
        'transition-${state.currentStepIndex}',
      ),
      GamePhase.runToGuide => (const RunToGuideScreen(), 'run-to-guide'),
      GamePhase.victory => (const VictoryScreen(), 'victory'),
    };

    final currentKey = ValueKey(key);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      // During the cross-fade both the old and new screen are in the tree.
      // Each Scaffold shows the root ScaffoldMessenger's SnackBar as a Hero
      // with the same tag, which asserts on the next route transition, so
      // heroes are disabled on the outgoing screen.
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: HeroMode(enabled: child.key == currentKey, child: child),
      ),
      child: KeyedSubtree(key: currentKey, child: screen),
    );
  }
}

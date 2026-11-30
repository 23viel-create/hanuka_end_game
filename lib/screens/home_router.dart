import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/game_state.dart';
import 'start_scan_screen.dart';
import 'stations/station_screens.dart';
import 'victory_screen.dart';

/// Declarative root: picks the screen purely from [GameState], so restoring
/// persisted progress or an admin jump always lands on the right screen.
class HomeRouter extends StatelessWidget {
  const HomeRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();

    final Widget screen;
    final String key;
    if (!state.hasStarted) {
      screen = const StartScanScreen();
      key = 'start';
    } else if (state.isFinished) {
      screen = const VictoryScreen();
      key = 'victory';
    } else {
      final station = state.currentStation!;
      screen = stationScreenFor(station);
      key = 'station-$station-${state.currentStepIndex}';
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: KeyedSubtree(key: ValueKey(key), child: screen),
    );
  }
}

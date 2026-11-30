import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/game_state.dart';
import '../theme.dart';

/// `MM:SS`, or `HH:MM:SS` from one hour on.
String formatRaceTime(Duration d) {
  final totalSeconds = d.inSeconds < 0 ? 0 : d.inSeconds;
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  final s = totalSeconds % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '${two(h)}:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// Live race clock. Computed from the persisted start timestamp on every
/// tick, so it is correct after the app was backgrounded or restarted.
class RaceTimerText extends StatefulWidget {
  const RaceTimerText({super.key, this.style});

  final TextStyle? style;

  @override
  State<RaceTimerText> createState() => _RaceTimerTextState();
}

class _RaceTimerTextState extends State<RaceTimerText> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = context.watch<GameState>().raceElapsed ?? Duration.zero;
    return Text(
      formatRaceTime(elapsed),
      // Digits and colons must read left-to-right even in RTL.
      textDirection: TextDirection.ltr,
      style: (widget.style ?? const TextStyle()).copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// Deep-blue strip under the AppBar: "שלב X מתוך 7" and the live race clock.
class RaceHeader extends StatelessWidget {
  const RaceHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();
    final textTheme = Theme.of(context).textTheme;
    final step = state.currentStepIndex + 1;
    return Material(
      color: AppColors.deepBlue,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LinearProgressIndicator(
            value:
                (state.currentStepIndex + (state.stationCompleted ? 1 : 0)) /
                GameState.totalSteps,
            minHeight: 5,
            color: AppColors.gold,
            backgroundColor: Colors.white24,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'שלב $step מתוך ${GameState.totalSteps}',
                    style: textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Icon(Icons.timer_outlined, color: AppColors.gold),
                const SizedBox(width: 6),
                RaceTimerText(
                  key: const ValueKey('race-timer'),
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.gold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

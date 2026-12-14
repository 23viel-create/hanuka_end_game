import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/station_info.dart';
import '../state/game_state.dart';
import '../theme.dart';
import '../widgets/race_timer.dart';
import '../widgets/settings_button.dart';
import '../widgets/feedback_on_mount.dart';
import '../services/feedback_service.dart';

/// Shown after a station is completed (AI, puzzle or guide pass): celebrates
/// and tells the team where to go physically next. Its state is persisted
/// (GameState.stationCompleted), so closing the app returns here.
class StationTransitionScreen extends StatelessWidget {
  const StationTransitionScreen({
    super.key,
    required this.completedStation,
    required this.nextStation,
  });

  final int? completedStation;
  final int? nextStation;

  static const String finalLegMessage =
      'סיימתם את כל 6 התחנות! גשו עכשיו למדריך המרכזי לקבל את חבילת 15 קלפי '
      'האותיות למשימת הגמר.';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();
    final textTheme = Theme.of(context).textTheme;
    final done = completedStation;
    final next = nextStation;
    final headingToFinal = next == GameState.finalStation;

    return Scaffold(
      appBar: AppBar(
        title: const Text('כל הכבוד!'),
        automaticallyImplyLeading: false,
        actions: const [SettingsButton()],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const RaceHeader(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const FeedbackOnMount(cue: FeedbackCue.success),
                  const SizedBox(height: 8),
                  const _SuccessBadge(),
                  const SizedBox(height: 16),
                  Text(
                    done == null
                        ? 'כל הכבוד!'
                        : 'כל הכבוד! עברתם את ${StationInfo.of(done).title}',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall?.copyWith(
                      color: AppColors.blue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Card(
                    margin: EdgeInsets.zero,
                    color: AppColors.lightGold,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            headingToFinal
                                ? Icons.support_agent
                                : Icons.directions_run,
                            color: AppColors.deepBlue,
                            size: 32,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              headingToFinal || next == null
                                  ? finalLegMessage
                                  : 'היעד הבא שלכם: '
                                        '${StationInfo.of(next).title}'
                                        ' — גשו לתחנה הפיזית!',
                              key: const ValueKey('next-destination'),
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(60),
                ),
                onPressed: state.continueToNextStation,
                icon: const Icon(Icons.arrow_back),
                label: const Text('המשך לתחנה הבאה'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gold badge with a check mark that pops in once (bounded animation).
class _SuccessBadge extends StatelessWidget {
  const _SuccessBadge();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.4, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.elasticOut,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Center(
        child: Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.gold,
            boxShadow: [
              BoxShadow(
                color: AppColors.gold.withValues(alpha: 0.5),
                blurRadius: 24,
                spreadRadius: 4,
              ),
            ],
          ),
          child: const Icon(Icons.check_rounded, size: 84, color: Colors.white),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/game_state.dart';
import '../theme.dart';
import '../widgets/fireworks.dart';
import '../widgets/race_timer.dart';
import '../widgets/settings_button.dart';
import '../widgets/feedback_on_mount.dart';
import '../services/feedback_service.dart';

/// Shown once a guide stopped the race clock: fireworks, the official final
/// time, and the Settings gear (so an admin can reset for the next team).
class VictoryScreen extends StatelessWidget {
  const VictoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final state = context.watch<GameState>();
    final elapsed = state.raceElapsed ?? Duration.zero;
    final groupWord = state.groupWord;

    return Scaffold(
      backgroundColor: AppColors.deepBlue,
      appBar: AppBar(
        title: const Text('ניצחון!'),
        automaticallyImplyLeading: false,
        actions: const [SettingsButton()],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.deepBlue, AppColors.blue],
              ),
            ),
          ),
          const Positioned.fill(child: Fireworks()),
          const FeedbackOnMount(cue: FeedbackCue.victory),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.emoji_events,
                      size: 110,
                      color: AppColors.gold,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'הצלחתם את כל המירוץ!',
                      textAlign: TextAlign.center,
                      style: textTheme.headlineLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Card(
                      margin: EdgeInsets.zero,
                      color: AppColors.warmWhite,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: const BorderSide(color: AppColors.gold, width: 3),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 18,
                        ),
                        child: Column(
                          children: [
                            Text(
                              'זמן המרוץ הרשמי',
                              style: textTheme.titleMedium?.copyWith(
                                color: AppColors.deepBlue,
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                formatRaceTime(elapsed),
                                key: const ValueKey('final-race-time'),
                                textDirection: TextDirection.ltr,
                                style: textTheme.displayLarge?.copyWith(
                                  color: AppColors.deepBlue,
                                  fontWeight: FontWeight.w900,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (groupWord.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        'המילה הסודית שלכם:',
                        style: textTheme.titleMedium?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                      Text(
                        groupWord,
                        style: textTheme.headlineMedium?.copyWith(
                          color: AppColors.gold,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'חג אורים שמח!',
                      style: textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

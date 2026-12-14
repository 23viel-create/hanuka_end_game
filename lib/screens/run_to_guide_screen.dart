import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets/guide_pass_button.dart';
import '../widgets/race_timer.dart';
import '../widgets/settings_button.dart';
import '../widgets/feedback_on_mount.dart';
import '../services/feedback_service.dart';

/// After the final station: the clock is still running until a guide scans
/// GUIDE|PASS here (or Admin simulates it), which records the finish time.
class RunToGuideScreen extends StatelessWidget {
  const RunToGuideScreen({super.key});

  static const String headline =
      'סיימתם את כל המשימות! רוצו עכשיו למדריך כדי לעצור את הטיימר ולסיים את '
      'המירוץ!';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.deepBlue,
      appBar: AppBar(
        title: const Text('ספרינט אחרון!'),
        automaticallyImplyLeading: false,
        actions: const [SettingsButton()],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const FeedbackOnMount(cue: FeedbackCue.success),
                  const Icon(
                    Icons.directions_run,
                    size: 88,
                    color: AppColors.gold,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    headline,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.gold, width: 3),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'הטיימר עדיין רץ!',
                          style: textTheme.titleMedium?.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                        // FittedBox keeps HH:MM:SS on one line at any font
                        // scale.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: RaceTimerText(
                            key: const ValueKey('run-to-guide-timer'),
                            style: textTheme.displayLarge?.copyWith(
                              color: AppColors.gold,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: GuidePassButton(
                style: GuidePassButtonStyle.filled,
                label: 'סריקת מדריך לעצירת הטיימר',
                icon: Icons.qr_code_scanner,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

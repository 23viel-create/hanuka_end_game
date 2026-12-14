import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/station_info.dart';
import '../state/game_state.dart';
import '../theme.dart';
import '../widgets/settings_button.dart';
import '../widgets/station_scaffold.dart';
import '../services/feedback_service.dart';

/// Pre-race screen shown after the START QR: welcome, first destination,
/// how to play, and "התחל מרוץ!" which starts the race clock.
class ReadyScreen extends StatelessWidget {
  const ReadyScreen({super.key});

  static const List<String> howToPlay = [
    'עוברים בין 7 תחנות, לפי הסדר שהאפליקציה מראה לכם.',
    'בכל תחנה: גשו לתחנה הפיזית, בצעו את המשימה ואשרו אותה באפליקציה.',
    'הטיימר רץ מהלחיצה על "התחל מרוץ!" ועד שהמדריך עוצר אותו בסוף.',
    'נתקעתם? מדריך יכול לאשר לכם מעבר בסריקת QR.',
  ];

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();
    final textTheme = Theme.of(context).textTheme;
    final first = state.stationForStep(0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('מוכנים?'),
        automaticallyImplyLeading: false,
        actions: const [SettingsButton()],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Icon(
              Icons.local_fire_department,
              size: 72,
              color: AppColors.gold,
            ),
            const SizedBox(height: 8),
            Text(
              'ברוכים הבאים למרוץ החנוכה!',
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(
                color: AppColors.blue,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            if (first != null)
              Card(
                margin: EdgeInsets.zero,
                color: AppColors.lightGold,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        'התחנה הראשונה שלכם:',
                        textAlign: TextAlign.center,
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        StationInfo.of(first).title,
                        key: const ValueKey('first-station'),
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.deepBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
            const InstructionCard(title: 'איך משחקים', instructions: howToPlay),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(64),
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.ink,
              ),
              onPressed: () {
                FeedbackService.unlock();
                state.startRace();
              },
              icon: const Icon(Icons.flag),
              label: const Text('התחל מרוץ!'),
            ),
          ],
        ),
      ),
    );
  }
}

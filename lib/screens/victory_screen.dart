import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/game_state.dart';
import '../theme.dart';
import '../widgets/settings_button.dart';

class VictoryScreen extends StatelessWidget {
  const VictoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final groupWord = context.select<GameState, String>((s) => s.groupWord);
    return Scaffold(
      appBar: AppBar(
        title: const Text('ניצחון!'),
        automaticallyImplyLeading: false,
        actions: const [SettingsButton()],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.emoji_events,
                  size: 120,
                  color: AppColors.gold,
                ),
                const SizedBox(height: 16),
                Text(
                  'כל הכבוד!',
                  textAlign: TextAlign.center,
                  style: textTheme.displaySmall?.copyWith(
                    color: AppColors.blue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'השלמתם את כל שבע התחנות של מסע החנוכה!',
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge,
                ),
                if (groupWord.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text('המילה הסודית שלכם:', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    groupWord,
                    style: textTheme.headlineLarge?.copyWith(
                      color: AppColors.gold,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Text('חג אורים שמח!', style: textTheme.titleLarge),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

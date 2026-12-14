import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/qr_parser.dart';
import '../state/game_state.dart';
import '../theme.dart';
import '../widgets/settings_button.dart';
import 'qr_scanner_screen.dart';
import '../services/feedback_service.dart';

/// First screen: the team scans its `START|<station>|<word>|<apiKey>` QR,
/// which initializes [GameState]; the root router then opens the first
/// station automatically.
class StartScanScreen extends StatelessWidget {
  const StartScanScreen({super.key});

  Future<void> _scan(BuildContext context) async {
    final state = context.read<GameState>();
    final start = await scanQr<StartQr>(
      context,
      title: 'סריקת קוד התחלה',
      instructions: 'כוונו את המצלמה לקוד ה-QR של הקבוצה',
    );
    if (start == null) return;
    await state.startGame(
      startStation: start.startStation,
      groupWord: start.groupWord,
      apiKey: start.apiKey,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('מסע חנוכה'),
        actions: const [SettingsButton()],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.local_fire_department,
                  size: 96,
                  color: AppColors.gold,
                ),
                const SizedBox(height: 16),
                Text(
                  'חג חנוכה שמח!',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineMedium?.copyWith(
                    color: AppColors.blue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'כדי להתחיל את המסע, סרקו את קוד ה-QR של הקבוצה שקיבלתם מהמדריך.',
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: () {
                    FeedbackService.unlock();
                    _scan(context);
                  },
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('סריקת קוד התחלה'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

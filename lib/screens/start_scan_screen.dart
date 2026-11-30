import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/qr_parser.dart';
import '../state/game_state.dart';
import '../theme.dart';
import '../widgets/settings_button.dart';

/// First screen: the team scans its START QR.
///
/// The camera scanner is a placeholder for now — the button opens a dialog
/// where the raw QR text can be typed/pasted, and it goes through the same
/// [QrPayload] parser the real scanner will use.
class StartScanScreen extends StatelessWidget {
  const StartScanScreen({super.key});

  Future<void> _handleRawQr(BuildContext context, String raw) async {
    final payload = QrPayload.parse(raw);
    final messenger = ScaffoldMessenger.of(context);
    switch (payload) {
      case StartQr(:final startStation, :final groupWord, :final apiKey):
        await context.read<GameState>().startGame(
          startStation: startStation,
          groupWord: groupWord,
          apiKey: apiKey,
        );
      case InvalidQr(:final message):
        messenger.showSnackBar(SnackBar(content: Text(message)));
      case GuidePassQr() || LetterQr():
        messenger.showSnackBar(
          const SnackBar(
            content: Text('יש לסרוק קודם את קוד ההתחלה של הקבוצה'),
          ),
        );
    }
  }

  Future<void> _openPlaceholderScanner(BuildContext context) async {
    final raw = await showDialog<String>(
      context: context,
      builder: (_) => const _ManualQrDialog(),
    );
    if (raw != null && raw.trim().isNotEmpty && context.mounted) {
      await _handleRawQr(context, raw);
    }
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
                  onPressed: () => _openPlaceholderScanner(context),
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

class _ManualQrDialog extends StatefulWidget {
  const _ManualQrDialog();

  @override
  State<_ManualQrDialog> createState() => _ManualQrDialogState();
}

class _ManualQrDialogState extends State<_ManualQrDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('סורק (זמני)'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'סורק המצלמה יתווסף בשלב הבא. בינתיים הקלידו את תוכן הקוד:',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            // QR payloads are Latin/mixed; keep the field LTR for editing.
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              hintText: 'START|4|חנוכה|AIzaSy...',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (v) => Navigator.of(context).pop(v),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('ביטול'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('אישור'),
        ),
      ],
    );
  }
}

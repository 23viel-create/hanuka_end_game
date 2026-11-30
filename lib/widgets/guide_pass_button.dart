import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../screens/qr_scanner_screen.dart';
import '../services/qr_parser.dart';
import '../state/game_state.dart';

/// Lets a guide override any station by scanning the `GUIDE|PASS` QR.
///
/// In Admin Mode the button offers "Simulate Guide Pass" as well, which runs
/// exactly the same completion path without needing the printed code.
class GuidePassButton extends StatelessWidget {
  const GuidePassButton({super.key, this.onPassed});

  /// Called just before the station is completed, so a station can clean up
  /// its in-progress data. The game then advances automatically.
  final Future<void> Function()? onPassed;

  Future<void> _complete(BuildContext context) async {
    final state = context.read<GameState>();
    final messenger = ScaffoldMessenger.of(context);
    await onPassed?.call();
    await state.applyGuidePass();
    messenger.showSnackBar(
      const SnackBar(content: Text('אישור מדריך התקבל – ממשיכים לתחנה הבאה!')),
    );
  }

  Future<void> _scan(BuildContext context) async {
    final pass = await scanQr<GuidePassQr>(
      context,
      title: 'אישור מדריך',
      instructions: 'המדריך/ה: סרקו את קוד המעבר',
    );
    if (pass != null && context.mounted) await _complete(context);
  }

  Future<void> _onPressed(BuildContext context) async {
    if (!context.read<GameState>().adminMode) {
      return _scan(context);
    }
    final choice = await showModalBottomSheet<_Choice>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: const Text('סריקת קוד מדריך'),
              onTap: () => Navigator.of(ctx).pop(_Choice.scan),
            ),
            ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: const Text('סימולציית מעבר מדריך (מנהל)'),
              onTap: () => Navigator.of(ctx).pop(_Choice.simulate),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    switch (choice) {
      case _Choice.scan:
        await _scan(context);
      case _Choice.simulate:
        await _complete(context);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => _onPressed(context),
      icon: const Icon(Icons.support_agent),
      label: const Text('אישור מדריך'),
    );
  }
}

enum _Choice { scan, simulate }

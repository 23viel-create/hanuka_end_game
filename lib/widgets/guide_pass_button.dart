import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../screens/qr_scanner_screen.dart';
import '../services/qr_parser.dart';
import '../state/game_state.dart';

enum GuidePassButtonStyle { filled, outlined, text }

/// Lets a guide override any station by scanning the `GUIDE|PASS` QR.
///
/// In Admin Mode the button offers "Simulate Guide Pass" as well, which runs
/// exactly the same completion path without needing the printed code.
class GuidePassButton extends StatelessWidget {
  const GuidePassButton({
    super.key,
    this.onPassed,
    this.style = GuidePassButtonStyle.outlined,
    this.label = defaultLabel,
    this.icon = Icons.support_agent,
  });

  static const String defaultLabel = 'אישור מדריך (סריקת QR)';

  final GuidePassButtonStyle style;
  final String label;
  final IconData icon;

  /// Called just before the station is completed, so a station can clean up
  /// its in-progress data. The game then advances automatically.
  final Future<void> Function()? onPassed;

  Future<void> _complete(BuildContext context) async {
    final state = context.read<GameState>();
    await onPassed?.call();
    // The router then shows the Transition / Victory screen.
    await state.applyGuidePass();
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
    void onPressed() => _onPressed(context);
    final icon = Icon(this.icon);
    final text = Text(label, textAlign: TextAlign.center);
    return switch (style) {
      GuidePassButtonStyle.filled => FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.secondary,
          foregroundColor: Colors.black,
        ),
        onPressed: onPressed,
        icon: icon,
        label: text,
      ),
      GuidePassButtonStyle.outlined => OutlinedButton.icon(
        onPressed: onPressed,
        icon: icon,
        label: text,
      ),
      GuidePassButtonStyle.text => TextButton.icon(
        onPressed: onPressed,
        icon: icon,
        label: text,
      ),
    };
  }
}

enum _Choice { scan, simulate }

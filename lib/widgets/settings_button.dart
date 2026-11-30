import 'package:material_ui/material_ui.dart';

import '../screens/settings_screen.dart';

/// App-bar action that opens the Settings screen.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'הגדרות',
      icon: const Icon(Icons.settings),
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
    );
  }
}

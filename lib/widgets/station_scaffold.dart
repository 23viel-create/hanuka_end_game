import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/station_info.dart';
import '../state/game_state.dart';
import '../theme.dart';
import 'guide_pass_button.dart';
import 'settings_button.dart';

/// Shared chrome for every station: title, step progress, settings access.
class StationScaffold extends StatelessWidget {
  const StationScaffold({
    super.key,
    required this.stationId,
    required this.body,
    this.onGuidePass,
    this.showGuideButton = true,
  });

  /// Hide the bottom guide button when the body already shows one (e.g. in
  /// a failure panel) to avoid duplicates.
  final bool showGuideButton;

  final int stationId;
  final Widget body;

  /// Optional cleanup run before a guide override completes the station.
  final Future<void> Function()? onGuidePass;

  @override
  Widget build(BuildContext context) {
    final info = StationInfo.of(stationId);
    final step = context.select<GameState, int>((s) => s.currentStepIndex);
    return Scaffold(
      appBar: AppBar(
        title: Text(info.label),
        automaticallyImplyLeading: false,
        actions: const [SettingsButton()],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(6),
          child: LinearProgressIndicator(
            value: (step + 1) / GameState.totalSteps,
            minHeight: 6,
            color: AppColors.gold,
            backgroundColor: Colors.white24,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(
                'שלב ${step + 1} מתוך ${GameState.totalSteps}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            Expanded(child: body),
            if (showGuideButton)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: GuidePassButton(onPassed: onGuidePass),
              ),
          ],
        ),
      ),
    );
  }
}

/// Title + bullet instructions card shown at the top of a station.
class InstructionCard extends StatelessWidget {
  const InstructionCard({
    super.key,
    required this.title,
    required this.instructions,
  });

  final String title;
  final List<String> instructions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.blue,
              ),
            ),
            const SizedBox(height: 8),
            for (final line in instructions)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsetsDirectional.only(top: 4, end: 8),
                      child: Icon(
                        Icons.local_fire_department,
                        size: 18,
                        color: AppColors.gold,
                      ),
                    ),
                    Expanded(child: Text(line, style: textTheme.bodyLarge)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

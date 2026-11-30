import 'package:material_ui/material_ui.dart';

import '../models/station_info.dart';
import '../theme.dart';
import 'guide_pass_button.dart';
import 'race_timer.dart';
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
    return Scaffold(
      appBar: AppBar(
        title: Text(info.title),
        automaticallyImplyLeading: false,
        actions: const [SettingsButton()],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Step progress + live race clock.
            const RaceHeader(),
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

/// Title + task description bullets + numbered "what to do" steps.
class InstructionCard extends StatelessWidget {
  const InstructionCard({
    super.key,
    required this.title,
    this.instructions = const [],
    this.steps = const [],
  });

  final String title;

  /// Free-form description bullets (what the task is).
  final List<String> instructions;

  /// Numbered physical steps (1-2-3: where to go and what to do in order).
  final List<String> steps;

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
            if (steps.isNotEmpty) ...[
              if (instructions.isNotEmpty) const SizedBox(height: 10),
              Text(
                'מה עושים?',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.blue,
                ),
              ),
              const SizedBox(height: 6),
              for (final (i, step) in steps.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsetsDirectional.only(end: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      Expanded(child: Text(step, style: textTheme.bodyLarge)),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

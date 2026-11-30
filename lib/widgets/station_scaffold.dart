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
  });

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
        title: Text(info.title),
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
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Center(child: GuidePassButton(onPassed: onGuidePass)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Temporary body used until each station's real content is built.
class StationPlaceholderBody extends StatelessWidget {
  const StationPlaceholderBody({super.key, required this.stationId});

  final int stationId;

  @override
  Widget build(BuildContext context) {
    final info = StationInfo.of(stationId);
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CircleAvatar(
              radius: 48,
              backgroundColor: AppColors.blue,
              child: Text(
                '$stationId',
                style: textTheme.displaySmall?.copyWith(color: Colors.white),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              info.title,
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              info.placeholderDescription,
              textAlign: TextAlign.center,
              style: textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

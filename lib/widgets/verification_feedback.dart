import 'package:material_ui/material_ui.dart';

import 'guide_pass_button.dart';

/// Loading indicator shown while Gemini checks a photo.
class VerifyingIndicator extends StatelessWidget {
  const VerifyingIndicator({super.key, this.text = 'בודקים את התמונה...'});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 12),
          Text(text, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

/// SPEC §4 fallback UX: the Hebrew reason plus "נסה שוב" and the guide
/// override button.
class FailurePanel extends StatelessWidget {
  const FailurePanel({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel = 'נסה שוב',
    this.showGuideButton = true,
    this.onGuidePass,
  });

  final String message;
  final VoidCallback onRetry;
  final String retryLabel;
  final bool showGuideButton;
  final Future<void> Function()? onGuidePass;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, color: scheme.onErrorContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    message,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(color: scheme.onErrorContainer),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(retryLabel),
            ),
            if (showGuideButton) ...[
              const SizedBox(height: 8),
              GuidePassButton(
                style: GuidePassButtonStyle.filled,
                onPassed: onGuidePass,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Green success card with a continue button.
class SuccessPanel extends StatelessWidget {
  const SuccessPanel({
    super.key,
    required this.message,
    required this.onContinue,
    this.continueLabel = 'המשך לתחנה הבאה',
  });

  final String message;
  final VoidCallback onContinue;
  final String continueLabel;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.check_circle, color: Colors.green.shade700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    message,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(color: Colors.green.shade900),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onContinue,
              icon: const Icon(Icons.arrow_back),
              label: Text(continueLabel),
            ),
          ],
        ),
      ),
    );
  }
}

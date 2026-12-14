import 'dart:async';

import 'package:flutter/services.dart';

import 'feedback_service.dart';

/// Picked by the conditional import in feedback_service.dart on non-web
/// platforms (Android / iOS native, and tests).
FeedbackBackend createFeedbackBackend() => NativeFeedbackBackend();

/// Native builds: haptics only (the system handles vibration permission).
class NativeFeedbackBackend implements FeedbackBackend {
  @override
  void unlock() {}

  @override
  void play(FeedbackCue cue) {
    switch (cue) {
      case FeedbackCue.scan:
        unawaited(HapticFeedback.mediumImpact());
      case FeedbackCue.success:
        unawaited(HapticFeedback.lightImpact());
      case FeedbackCue.error:
        unawaited(HapticFeedback.heavyImpact());
      case FeedbackCue.victory:
        unawaited(HapticFeedback.heavyImpact());
        unawaited(
          Future<void>.delayed(
            const Duration(milliseconds: 180),
            HapticFeedback.heavyImpact,
          ),
        );
    }
  }
}

import 'package:flutter/foundation.dart';

import 'feedback_backend_native.dart'
    if (dart.library.js_interop) 'feedback_backend_web.dart'
    as impl;

/// The moments that get sound / vibration feedback.
enum FeedbackCue {
  /// A QR code was read successfully.
  scan,

  /// Correct answer, approved photo, station complete.
  success,

  /// Wrong answer, timeout, rejected photo.
  error,

  /// The guide stopped the clock: race won.
  victory,
}

/// Platform side of [FeedbackService].
abstract class FeedbackBackend {
  /// Called on user gestures; on the web this creates / resumes the
  /// AudioContext, which mobile browsers only allow inside a user gesture.
  void unlock();

  void play(FeedbackCue cue);
}

/// Lightweight sound + vibration feedback, no asset files.
///
/// - Web (`feedback_backend_web.dart`): tones synthesized with the Web Audio
///   API, plus `navigator.vibrate` where supported (Android Chrome; iOS
///   Safari has no Vibration API and stays silent on that part).
/// - Android / iOS native (`feedback_backend_native.dart`): HapticFeedback.
///
/// Feedback must never break the game, so every call swallows errors.
class FeedbackService {
  FeedbackService._();

  static FeedbackBackend _backend = impl.createFeedbackBackend();

  /// Replace the backend (tests); null restores the platform default.
  @visibleForTesting
  static set debugBackend(FeedbackBackend? backend) =>
      _backend = backend ?? impl.createFeedbackBackend();

  static void unlock() {
    try {
      _backend.unlock();
    } catch (e) {
      debugPrint('Feedback unlock failed: $e');
    }
  }

  static void play(FeedbackCue cue) {
    try {
      _backend.play(cue);
    } catch (e) {
      debugPrint('Feedback $cue failed: $e');
    }
  }
}

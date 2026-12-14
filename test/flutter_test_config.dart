import 'dart:async';

import 'package:hanukkah_hunt/services/feedback_service.dart';
import 'package:hanukkah_hunt/widgets/fireworks.dart';

import 'feedback_recorder.dart';

/// Runs before every test file: the Victory screen's fireworks loop forever,
/// which would make `pumpAndSettle` time out, so tests get a static frame.
/// (The screenshot test re-enables them and uses bounded pumps.)
/// Feedback (sound / vibration) goes to a silent recorder.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Fireworks.enabled = false;
  // No real haptics / sounds (or their timers) in tests; record cues instead.
  FeedbackService.debugBackend = feedbackRecorder;
  await testMain();
}

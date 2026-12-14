import 'package:hanukkah_hunt/services/feedback_service.dart';

/// Silent feedback backend for tests: records what would have played.
class FeedbackRecorder implements FeedbackBackend {
  final List<FeedbackCue> cues = [];
  int unlocks = 0;

  @override
  void unlock() => unlocks++;

  @override
  void play(FeedbackCue cue) => cues.add(cue);
}

/// Shared instance installed by flutter_test_config.dart.
final FeedbackRecorder feedbackRecorder = FeedbackRecorder();

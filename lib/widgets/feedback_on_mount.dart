import 'package:material_ui/material_ui.dart';

import '../services/feedback_service.dart';

/// Plays [cue] once when it is first built (e.g. when a screen appears).
class FeedbackOnMount extends StatefulWidget {
  const FeedbackOnMount({super.key, required this.cue});

  final FeedbackCue cue;

  @override
  State<FeedbackOnMount> createState() => _FeedbackOnMountState();
}

class _FeedbackOnMountState extends State<FeedbackOnMount> {
  @override
  void initState() {
    super.initState();
    FeedbackService.play(widget.cue);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

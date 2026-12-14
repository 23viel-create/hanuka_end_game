import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/station_content.dart';
import '../services/gemini_service.dart';
import '../services/image_capture_service.dart';
import '../services/station_services.dart';
import '../state/game_state.dart';
import 'station_scaffold.dart';
import 'verification_feedback.dart';
import '../services/feedback_service.dart';

/// Generic single-photo AI station (Stations 2, 3, 4, 6):
/// instructions → camera → preview → Gemini check → success / fallback.
class PhotoVerificationStation extends StatefulWidget {
  const PhotoVerificationStation({super.key, required this.content});

  final PhotoStationContent content;

  @override
  State<PhotoVerificationStation> createState() =>
      _PhotoVerificationStationState();
}

enum _Phase { idle, verifying, passed, failed }

class _PhotoVerificationStationState extends State<PhotoVerificationStation> {
  late final StationServices _services = StationServices.of(context);
  late final ImageCaptureService _capture = _services.capture();
  GeminiService? _gemini;

  CapturedImage? _image;
  _Phase _phase = _Phase.idle;
  String? _message;

  /// True when the last failure was technical (network/quota/...), so
  /// "retry" should resend the same photo instead of taking a new one.
  bool _technicalFailure = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _recoverLostPhoto());
  }

  @override
  void dispose() {
    _gemini?.close();
    super.dispose();
  }

  /// Recreated if an admin changes the API key while on this station.
  GeminiService get _service {
    final key = context.read<GameState>().apiKey;
    if (_gemini?.apiKey != key) {
      _gemini?.close();
      _gemini = _services.gemini(key);
    }
    return _gemini!;
  }

  Future<void> _recoverLostPhoto() async {
    try {
      final lost = await _capture.retrieveLostImage();
      if (lost != null && mounted && _image == null) {
        setState(() => _image = lost);
        await _verify();
      }
    } catch (_) {
      // Nothing to recover.
    }
  }

  Future<void> _takePhoto() async {
    final CapturedImage? image;
    try {
      image = await _capture.capture();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.failed;
        _technicalFailure = false;
        _message = 'לא ניתן לפתוח את המצלמה. ודאו שיש הרשאה למצלמה ונסו שוב.';
      });
      return;
    }
    if (image == null || !mounted) return; // cancelled
    setState(() => _image = image);
    await _verify();
  }

  Future<void> _verify() async {
    final image = _image;
    if (image == null) return;
    setState(() {
      _phase = _Phase.verifying;
      _message = null;
    });
    try {
      final verdict = await _service.verifyImage(
        image: image.bytes,
        task: widget.content.aiTask,
      );
      if (!mounted) return;
      if (verdict.passed && !widget.content.guideConfirmsAfterSuccess) {
        // Straight to the Transition screen, which does the celebrating.
        await context.read<GameState>().completeCurrentStation();
        return;
      }
      setState(() {
        _phase = verdict.passed ? _Phase.passed : _Phase.failed;
        FeedbackService.play(
          verdict.passed ? FeedbackCue.success : FeedbackCue.error,
        );
        _technicalFailure = false;
        _message = verdict.reason.isNotEmpty
            ? verdict.reason
            : (verdict.passed ? 'מעולה!' : 'התמונה לא אושרה. נסו שוב.');
      });
    } on GeminiException catch (e) {
      if (!mounted) return;
      FeedbackService.play(FeedbackCue.error);
      setState(() {
        _phase = _Phase.failed;
        _technicalFailure = e.isRetryable;
        _message = e.messageHe;
      });
    }
  }

  void _retry() => _technicalFailure ? _verify() : _takePhoto();

  @override
  Widget build(BuildContext context) {
    final c = widget.content;
    return StationScaffold(
      stationId: c.id,
      showGuideButton: _phase != _Phase.failed && _phase != _Phase.passed,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InstructionCard(
            title: c.title,
            instructions: c.instructions,
            steps: c.steps,
          ),
          const SizedBox(height: 16),
          _PhotoPreview(
            image: _image,
            enabled: _phase != _Phase.verifying && _phase != _Phase.passed,
            onCapture: _takePhoto,
          ),
          const SizedBox(height: 16),
          switch (_phase) {
            _Phase.idle => const SizedBox.shrink(),
            _Phase.verifying => const VerifyingIndicator(),
            // Only reached when a guide must confirm (Station 4).
            _Phase.passed => GuideConfirmPanel(aiReason: _message),
            _Phase.failed => FailurePanel(
              message: _message ?? 'התמונה לא אושרה.',
              onRetry: _retry,
            ),
          },
        ],
      ),
    );
  }
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({
    required this.image,
    required this.enabled,
    required this.onCapture,
  });

  final CapturedImage? image;
  final bool enabled;
  final VoidCallback onCapture;

  @override
  Widget build(BuildContext context) {
    final img = image;
    if (img == null) {
      return AspectRatio(
        aspectRatio: 4 / 3,
        child: Material(
          color: Colors.black12,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: enabled ? onCapture : null,
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.photo_camera, size: 64),
                SizedBox(height: 8),
                Text('צלמו תמונה'),
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.memory(
            img.bytes,
            height: 280,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const SizedBox(
              height: 120,
              child: Icon(Icons.broken_image, size: 48),
            ),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: enabled ? onCapture : null,
          icon: const Icon(Icons.photo_camera),
          label: const Text('צילום מחדש'),
        ),
      ],
    );
  }
}

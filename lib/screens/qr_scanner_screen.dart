import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../services/camera_gate.dart';
import '../services/qr_parser.dart';
import '../state/game_state.dart';
import '../theme.dart';
import '../services/feedback_service.dart';

/// Opens the full-screen QR scanner and resolves with the first scanned
/// payload of type [T] that passes [validate], or null if the user backs out.
///
/// Codes of another type (e.g. a LETTER code on the start screen) or codes
/// rejected by [validate] show an inline Hebrew error and scanning continues.
Future<T?> scanQr<T extends QrPayload>(
  BuildContext context, {
  required String title,
  required String instructions,
  String? Function(T payload)? validate,
}) async {
  final result = await Navigator.of(context).push<T>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => QrScannerScreen<T>(
        title: title,
        instructions: instructions,
        validate: validate,
      ),
    ),
  );
  // Don't hand control back until the scanner's camera is released, so a
  // following image_picker capture never competes for the camera.
  await CameraGate.waitUntilReleased();
  return result;
}

class QrScannerScreen<T extends QrPayload> extends StatefulWidget {
  const QrScannerScreen({
    super.key,
    required this.title,
    required this.instructions,
    this.validate,
  });

  final String title;
  final String instructions;
  final String? Function(T payload)? validate;

  /// Tests can force the web code paths (kIsWeb is a compile-time constant).
  @visibleForTesting
  static bool? debugIsWebOverride;

  /// How long after a start the web health check looks for real video.
  static const Duration webHealthCheckDelay = Duration(milliseconds: 1800);

  @override
  State<QrScannerScreen<T>> createState() => _QrScannerScreenState<T>();
}

class _QrScannerScreenState<T extends QrPayload>
    extends State<QrScannerScreen<T>>
    with WidgetsBindingObserver {
  // We own the controller, so we also own its lifecycle: the MobileScanner
  // widget only auto-handles app lifecycle for controllers it creates itself.
  final MobileScannerController _controller = MobileScannerController(
    autoStart: false,
    facing: CameraFacing.back,
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal,
  );

  StreamSubscription<BarcodeCapture>? _subscription;
  String? _error;
  Timer? _errorTimer;
  bool _done = false;

  /// The camera was stopped by an app lifecycle change (not by the user),
  /// so it should be restarted when the app comes back.
  bool _pausedByLifecycle = false;

  /// Web: checks shortly after each start that video frames really arrive.
  Timer? _healthCheck;
  int _autoRestarts = 0;
  static const int _maxAutoRestarts = 2;

  /// The direction we asked for last (the browser may not report one).
  CameraFacing _facing = CameraFacing.back;

  bool get _isWeb => QrScannerScreen.debugIsWebOverride ?? kIsWeb;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subscription = _controller.barcodes.listen(_onDetect);
    // Start after the first frame so the MobileScanner widget is attached.
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start({CameraFacing? facing}) async {
    if (!mounted || _done) return;
    final value = _controller.value;
    if (value.isStarting || value.isRunning) return;
    if (facing != null) _facing = facing;
    try {
      await _controller.start(cameraDirection: _facing);
    } on MobileScannerException {
      // Stored in controller.value.error and shown by the errorBuilder.
    } on Object catch (e) {
      debugPrint('Scanner start failed: $e');
    }
    if (mounted && _isWeb) _scheduleHealthCheck();
  }

  /// Stops and starts again (retry button, camera switch, auto-recovery).
  Future<void> _restart({CameraFacing? facing}) async {
    _healthCheck?.cancel();
    if (_controller.value.isStarting) return; // already (re)starting
    try {
      await _controller.stop();
    } on Object catch (e) {
      debugPrint('Scanner stop failed: $e');
    }
    await _start(facing: facing);
  }

  /// Web post-permission race: on first load the browser can report the
  /// camera as started before any frame arrives (0x0 video, black preview),
  /// or a start can lose a race with the permission popup. Give it a moment,
  /// then restart a couple of times if it is not actually showing video.
  void _scheduleHealthCheck() {
    _healthCheck?.cancel();
    _healthCheck = Timer(QrScannerScreen.webHealthCheckDelay, () {
      if (!mounted || _done) return;
      final value = _controller.value;
      final noVideo = value.isRunning && value.size.isEmpty;
      final lostRace = switch (value.error?.errorCode) {
        MobileScannerErrorCode.controllerInitializing ||
        MobileScannerErrorCode.controllerAlreadyInitialized ||
        MobileScannerErrorCode.controllerDisposed ||
        MobileScannerErrorCode.controllerNotAttached => true,
        _ => false,
      };
      if ((noVideo || lostRace) && _autoRestarts < _maxAutoRestarts) {
        _autoRestarts++;
        unawaited(_restart());
      }
    });
  }

  /// Camera switch button. On Android this toggles front/back; in mobile
  /// browsers it re-opens the camera stream, which also gets a phone off a
  /// black/odd rear lens. Falls back to an explicit restart when the
  /// browser doesn't report which way the camera faces.
  Future<void> _switchCamera() async {
    final value = _controller.value;
    if (value.isStarting) return;
    final next = _facing == CameraFacing.front
        ? CameraFacing.back
        : CameraFacing.front;
    _autoRestarts = 0;
    if (value.isRunning &&
        (value.cameraDirection == CameraFacing.front ||
            value.cameraDirection == CameraFacing.back)) {
      try {
        await _controller.switchCamera();
        _facing = _controller.value.cameraDirection == CameraFacing.front
            ? CameraFacing.front
            : CameraFacing.back;
        if (_isWeb) _scheduleHealthCheck();
        return;
      } on Object catch (e) {
        debugPrint('switchCamera failed, restarting instead: $e');
      }
    }
    await _restart(facing: next);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_done) return;
    switch (state) {
      case AppLifecycleState.resumed:
        if (_pausedByLifecycle) {
          _pausedByLifecycle = false;
          unawaited(_start());
        }
      case AppLifecycleState.inactive:
        // On the web, "inactive" only means the page lost focus: the camera
        // permission popup, or the player touching the live <video>
        // preview. Stopping here is what left a black scanner on mobile
        // browsers, so the web ignores it. Native apps pause as before.
        if (!_isWeb) _pauseForLifecycle();
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        // Web: tab / browser backgrounded. iOS Safari ends camera tracks
        // then, so stop cleanly and start a fresh stream on return.
        if (_isWeb) _pauseForLifecycle();
      case AppLifecycleState.detached:
        break;
    }
  }

  void _pauseForLifecycle() {
    if (!_controller.value.isRunning) return;
    _pausedByLifecycle = true;
    _healthCheck?.cancel();
    unawaited(_controller.stop());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _errorTimer?.cancel();
    _healthCheck?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
    // dispose() stops the camera and releases the platform session.
    CameraGate.track(_controller.dispose());
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty) continue;
      if (_accept(raw)) return;
    }
  }

  /// Returns true when [raw] was accepted and the screen is closing.
  bool _accept(String raw) {
    final payload = QrPayload.parse(raw);
    final String? error = switch (payload) {
      InvalidQr(:final message) => message,
      T() => widget.validate?.call(payload),
      _ => 'הקוד שנסרק אינו מתאים לשלב הזה',
    };
    if (error != null) {
      _showError(error);
      return false;
    }
    _done = true;
    FeedbackService.play(FeedbackCue.scan);
    CameraGate.track(_controller.stop());
    Navigator.of(context).pop(payload as T);
    return true;
  }

  void _showError(String message) {
    _errorTimer?.cancel();
    setState(() => _error = message);
    _errorTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _error = null);
    });
  }

  Future<void> _manualEntry() async {
    await _controller.stop();
    if (!mounted) return;
    final raw = await showDialog<String>(
      context: context,
      builder: (_) => const _ManualQrDialog(),
    );
    if (!mounted) return;
    if (raw != null && raw.trim().isNotEmpty && _accept(raw)) return;
    unawaited(_start());
  }

  @override
  Widget build(BuildContext context) {
    final adminMode = context.select<GameState, bool>((s) => s.adminMode);
    return PopScope(
      // Back button / gesture: stop the camera right away (dispose only runs
      // after the exit animation) so the caller gets a released camera.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_done) CameraGate.track(_controller.stop());
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            ValueListenableBuilder<MobileScannerState>(
              valueListenable: _controller,
              builder: (context, state, _) {
                if (state.torchState == TorchState.unavailable) {
                  return const SizedBox.shrink();
                }
                final on = state.torchState == TorchState.on;
                return IconButton(
                  tooltip: on ? 'כיבוי פנס' : 'הדלקת פנס',
                  icon: Icon(on ? Icons.flash_on : Icons.flash_off),
                  onPressed: _controller.toggleTorch,
                );
              },
            ),
            // Typing a code is an admin-only testing aid, so players can't
            // simply type GUIDE|PASS.
            if (adminMode)
              IconButton(
                tooltip: 'הקלדת קוד ידנית',
                icon: const Icon(Icons.keyboard),
                onPressed: _manualEntry,
              ),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final side = constraints.biggest.shortestSide * 0.7;
            final scanWindow = Rect.fromCenter(
              center: constraints.biggest.center(Offset.zero),
              width: side,
              height: side,
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  scanWindow: scanWindow,
                  // Hebrew "starting" screen instead of a silent black box.
                  placeholderBuilder: (context) =>
                      _ScannerStarting(onRetry: _restart),
                  errorBuilder: (context, error) => _ScannerError(
                    error: error,
                    isWeb: _isWeb,
                    onRetry: () {
                      _autoRestarts = 0;
                      _restart();
                    },
                  ),
                ),
                // Running but no video frames yet (0x0): still "starting".
                ValueListenableBuilder<MobileScannerState>(
                  valueListenable: _controller,
                  builder: (context, value, _) =>
                      value.isRunning && value.size.isEmpty
                      ? _ScannerStarting(onRetry: _restart)
                      : const SizedBox.shrink(),
                ),
                IgnorePointer(
                  child: CustomPaint(painter: _ScanWindowPainter(scanWindow)),
                ),
                Positioned(
                  top: 16,
                  left: 16,
                  right: 16,
                  child: _Banner(
                    text: widget.instructions,
                    color: Colors.black54,
                  ),
                ),
                if (_error != null)
                  Positioned(
                    bottom: 96,
                    left: 16,
                    right: 16,
                    child: _Banner(text: _error!, color: Colors.red.shade700),
                  ),
                // Camera switch: cycles the camera when a phone opens a
                // black / wrong lens (common on multi-lens Androids in
                // browsers).
                Positioned(
                  bottom: 24,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: ValueListenableBuilder<MobileScannerState>(
                      valueListenable: _controller,
                      builder: (context, value, _) => FilledButton.icon(
                        key: const ValueKey('switch-camera'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.black54,
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white54),
                        ),
                        onPressed: value.isStarting ? null : _switchCamera,
                        icon: const Icon(Icons.cameraswitch),
                        label: const Text('החלפת מצלמה'),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: Colors.white),
      ),
    );
  }
}

class _ScannerError extends StatelessWidget {
  const _ScannerError({
    required this.error,
    required this.isWeb,
    required this.onRetry,
  });

  final MobileScannerException error;
  final bool isWeb;
  final VoidCallback onRetry;

  String get _message => switch (error.errorCode) {
    MobileScannerErrorCode.permissionDenied =>
      isWeb
          ? 'אין הרשאה למצלמה. אשרו גישה למצלמה בהגדרות האתר בדפדפן '
                '(סמל המנעול ליד הכתובת), ואז לחצו "נסה שוב".'
          : 'אין הרשאה למצלמה. יש לאשר גישה למצלמה בהגדרות הטלפון ולנסות שוב.',
    MobileScannerErrorCode.unsupported =>
      isWeb
          ? 'הדפדפן לא מאפשר גישה למצלמה. ודאו שהאתר נפתח בכתובת https ושיש '
                'לטלפון מצלמה.'
          : 'לא נמצאה מצלמה במכשיר הזה.',
    _ =>
      'לא הצלחנו להפעיל את המצלמה. אם אפליקציה או לשונית אחרת משתמשת '
          'במצלמה – סגרו אותה, ולחצו "נסה שוב".',
  };

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography, color: Colors.white, size: 64),
              const SizedBox(height: 16),
              Text(
                _message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('נסה שוב'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown while the camera is starting (instead of the plugin's black box).
/// After a few seconds it offers a retry, in case the browser got stuck.
class _ScannerStarting extends StatefulWidget {
  const _ScannerStarting({required this.onRetry});

  final VoidCallback onRetry;

  @override
  State<_ScannerStarting> createState() => _ScannerStartingState();
}

class _ScannerStartingState extends State<_ScannerStarting> {
  static const Duration _showRetryAfter = Duration(seconds: 6);
  Timer? _timer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_showRetryAfter, () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ColoredBox(
      key: const ValueKey('scanner-starting'),
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: Colors.white),
              const SizedBox(height: 16),
              Text(
                'מפעילים את המצלמה...',
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                'אם מופיעה בקשת הרשאה – אשרו גישה למצלמה.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(color: Colors.white70),
              ),
              if (_slow) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    setState(() => _slow = false);
                    _timer?.cancel();
                    _timer = Timer(_showRetryAfter, () {
                      if (mounted) setState(() => _slow = true);
                    });
                    widget.onRetry();
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('נסה שוב'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Dims everything outside the scan window and draws a gold frame.
class _ScanWindowPainter extends CustomPainter {
  _ScanWindowPainter(this.window);

  final Rect window;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(window, const Radius.circular(16));
    final background = Path()..addRect(Offset.zero & size);
    final cutout = Path()..addRRect(rrect);
    canvas.drawPath(
      Path.combine(PathOperation.difference, background, cutout),
      Paint()..color = Colors.black45,
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = AppColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(_ScanWindowPainter old) => old.window != window;
}

class _ManualQrDialog extends StatefulWidget {
  const _ManualQrDialog();

  @override
  State<_ManualQrDialog> createState() => _ManualQrDialogState();
}

class _ManualQrDialogState extends State<_ManualQrDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('הקלדת קוד (מנהל)'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textDirection: TextDirection.ltr,
        decoration: const InputDecoration(
          hintText: 'START|4|חנוכה|AIzaSy...',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('ביטול'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('אישור'),
        ),
      ],
    );
  }
}

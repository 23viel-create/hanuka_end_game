import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../services/camera_gate.dart';
import '../services/qr_parser.dart';
import '../state/game_state.dart';
import '../theme.dart';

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
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  StreamSubscription<BarcodeCapture>? _subscription;
  String? _error;
  Timer? _errorTimer;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subscription = _controller.barcodes.listen(_onDetect);
    // Start after the first frame so the MobileScanner widget is attached.
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    if (!mounted || _done) return;
    try {
      await _controller.start();
    } on MobileScannerException {
      // Surfaced to the user via errorBuilder.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.hasCameraPermission) return;
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_start());
      case AppLifecycleState.inactive:
        unawaited(_controller.stop());
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _errorTimer?.cancel();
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
                  errorBuilder: (context, error) =>
                      _ScannerError(error: error, onRetry: _start),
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
                    bottom: 32,
                    left: 16,
                    right: 16,
                    child: _Banner(text: _error!, color: Colors.red.shade700),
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
  const _ScannerError({required this.error, required this.onRetry});

  final MobileScannerException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final message = switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied =>
        'אין הרשאה למצלמה. יש לאשר גישה למצלמה בהגדרות הטלפון ולנסות שוב.',
      MobileScannerErrorCode.unsupported => 'לא נמצאה מצלמה במכשיר הזה.',
      _ => 'לא ניתן להפעיל את המצלמה. נסו שוב.',
    };
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography, color: Colors.white, size: 64),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('נסו שוב'),
              ),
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

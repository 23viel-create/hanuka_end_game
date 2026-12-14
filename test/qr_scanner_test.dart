import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/screens/qr_scanner_screen.dart';
import 'package:hanukkah_hunt/services/feedback_service.dart';
import 'package:hanukkah_hunt/services/qr_parser.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'feedback_recorder.dart';

/// Fake camera backend standing in for the Android / browser plugin.
class FakeScannerPlatform extends MobileScannerPlatform {
  final List<CameraFacing> starts = [];
  int stops = 0;

  /// Per-start behaviour; defaults to a working 1280x720 camera.
  Future<MobileScannerViewAttributes> Function(StartOptions options, int n)?
  onStart;

  final _barcodes = StreamController<BarcodeCapture?>.broadcast();

  void emit(String raw) =>
      _barcodes.add(BarcodeCapture(barcodes: [Barcode(rawValue: raw)]));

  static MobileScannerViewAttributes working(CameraFacing facing) =>
      MobileScannerViewAttributes(
        cameraDirection: facing,
        currentTorchMode: TorchState.unavailable,
        size: const Size(1280, 720),
        numberOfCameras: 2,
      );

  @override
  Stream<BarcodeCapture?> get barcodesStream => _barcodes.stream;
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Widget buildCameraView() =>
      const ColoredBox(key: ValueKey('camera-view'), color: Colors.green);
  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) {
    starts.add(startOptions.cameraDirection);
    return onStart?.call(startOptions, starts.length) ??
        Future.value(working(startOptions.cameraDirection));
  }

  @override
  Future<void> stop() async => stops++;
  @override
  Future<void> pause() async {}
  @override
  Future<void> dispose() async {}
  @override
  Future<void> updateScanWindow(Rect? window) async {}
}

void main() {
  late FakeScannerPlatform platform;
  late MobileScannerPlatform original;

  setUpAll(() => original = MobileScannerPlatform.instance);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    platform = FakeScannerPlatform();
    MobileScannerPlatform.instance = platform;
  });
  tearDown(() => QrScannerScreen.debugIsWebOverride = null);
  tearDownAll(() => MobileScannerPlatform.instance = original);

  Future<void> pumpScanner(WidgetTester tester, {bool web = false}) async {
    QrScannerScreen.debugIsWebOverride = web;
    late GameState state;
    await tester.runAsync(() async => state = await GameState.load());
    await tester.pumpWidget(
      ChangeNotifierProvider<GameState>.value(
        value: state,
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: QrScannerScreen<StartQr>(
              title: 'סריקה',
              instructions: 'כוונו את המצלמה',
            ),
          ),
        ),
      ),
    );
    await tester.pump(); // post-frame start
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('starts the back camera and shows the preview', (tester) async {
    await pumpScanner(tester);
    await settle(tester);
    expect(platform.starts, [CameraFacing.back]);
    expect(find.byKey(const ValueKey('camera-view')), findsOneWidget);
    expect(find.text('החלפת מצלמה'), findsOneWidget);
  });

  testWidgets('Hebrew placeholder while the camera is starting', (
    tester,
  ) async {
    final pending = Completer<MobileScannerViewAttributes>();
    platform.onStart = (_, _) => pending.future;
    await pumpScanner(tester);
    expect(find.text('מפעילים את המצלמה...'), findsOneWidget);
    expect(find.text('נסה שוב'), findsNothing);
    await tester.pump(const Duration(seconds: 7)); // slow start → retry offered
    expect(find.text('נסה שוב'), findsOneWidget);
    pending.complete(FakeScannerPlatform.working(CameraFacing.back));
    await settle(tester);
    expect(find.byKey(const ValueKey('camera-view')), findsOneWidget);
  });

  testWidgets('camera switch button cycles the camera', (tester) async {
    await pumpScanner(tester);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('switch-camera')));
    await settle(tester);
    expect(platform.starts, [CameraFacing.back, CameraFacing.front]);
    expect(platform.stops, greaterThanOrEqualTo(1));
    await tester.tap(find.byKey(const ValueKey('switch-camera')));
    await settle(tester);
    expect(platform.starts.last, CameraFacing.back);
  });

  testWidgets('switch works even when the browser reports no direction', (
    tester,
  ) async {
    platform.onStart = (o, _) async => MobileScannerViewAttributes(
      cameraDirection: CameraFacing.unknown,
      currentTorchMode: TorchState.unavailable,
      size: const Size(1280, 720),
    );
    await pumpScanner(tester, web: true);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('switch-camera')));
    await settle(tester);
    expect(platform.starts, [CameraFacing.back, CameraFacing.front]);
  });

  testWidgets('stream failure → Hebrew error with working "נסה שוב"', (
    tester,
  ) async {
    platform.onStart = (o, n) async {
      if (n == 1) {
        throw const MobileScannerException(
          errorCode: MobileScannerErrorCode.genericError,
          errorDetails: MobileScannerErrorDetails(message: 'NotReadableError'),
        );
      }
      return FakeScannerPlatform.working(o.cameraDirection);
    };
    await pumpScanner(tester);
    await settle(tester);
    expect(find.textContaining('לא הצלחנו להפעיל את המצלמה'), findsOneWidget);
    expect(find.byKey(const ValueKey('camera-view')), findsNothing);

    await tester.tap(find.text('נסה שוב'));
    await settle(tester);
    expect(platform.starts, hasLength(2));
    expect(find.byKey(const ValueKey('camera-view')), findsOneWidget);
    expect(find.textContaining('לא הצלחנו'), findsNothing);
  });

  testWidgets('web: permission denied explains browser site settings', (
    tester,
  ) async {
    platform.onStart = (_, _) async => throw const MobileScannerException(
      errorCode: MobileScannerErrorCode.permissionDenied,
    );
    await pumpScanner(tester, web: true);
    await settle(tester);
    expect(find.textContaining('בהגדרות האתר בדפדפן'), findsOneWidget);
    expect(find.text('נסה שוב'), findsOneWidget);
  });

  testWidgets('web: focus loss (permission popup / touching video) keeps '
      'the camera running', (tester) async {
    await pumpScanner(tester, web: true);
    await settle(tester);
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settle(tester);
    expect(platform.stops, 0);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(platform.starts, hasLength(1));
    expect(find.byKey(const ValueKey('camera-view')), findsOneWidget);
  });

  testWidgets('web: backgrounded tab stops, coming back restarts', (
    tester,
  ) async {
    await pumpScanner(tester, web: true);
    await settle(tester);
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await settle(tester);
    expect(platform.stops, 1);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(platform.starts, hasLength(2));
    expect(find.byKey(const ValueKey('camera-view')), findsOneWidget);
  });

  testWidgets('android: inactive pauses and resumed restarts (as before)', (
    tester,
  ) async {
    await pumpScanner(tester);
    await settle(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settle(tester);
    expect(platform.stops, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(platform.starts, hasLength(2));
  });

  testWidgets('web: started with no video (0x0) → automatic restart', (
    tester,
  ) async {
    platform.onStart = (o, n) async => n == 1
        ? MobileScannerViewAttributes(
            cameraDirection: o.cameraDirection,
            currentTorchMode: TorchState.unavailable,
            size: Size.zero, // black: no frames after the permission prompt
          )
        : FakeScannerPlatform.working(o.cameraDirection);
    await pumpScanner(tester, web: true);
    await settle(tester);
    expect(find.text('מפעילים את המצלמה...'), findsOneWidget);
    await tester.pump(QrScannerScreen.webHealthCheckDelay);
    await settle(tester);
    expect(platform.starts, hasLength(2));
    expect(find.byKey(const ValueKey('camera-view')), findsOneWidget);
    expect(find.text('מפעילים את המצלמה...'), findsNothing);
  });

  testWidgets('scanQr returns the scanned START code and closes', (
    tester,
  ) async {
    QrScannerScreen.debugIsWebOverride = true;
    late GameState state;
    await tester.runAsync(() async => state = await GameState.load());
    StartQr? result;
    await tester.pumpWidget(
      ChangeNotifierProvider<GameState>.value(
        value: state,
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await scanQr<StartQr>(
                context,
                title: 'סריקה',
                instructions: 'כוונו את המצלמה',
              ),
              child: const Text('scan'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('scan'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('camera-view')), findsOneWidget);

    platform.emit('START|4|חנוכה|KEY');
    await tester.pumpAndSettle();
    expect(result?.startStation, 4);
    expect(result?.groupWord, 'חנוכה');
    expect(find.byKey(const ValueKey('camera-view')), findsNothing);
    expect(platform.stops, greaterThanOrEqualTo(1), reason: 'camera released');
    expect(feedbackRecorder.cues.last, FeedbackCue.scan);
  });
}

import 'dart:async';

/// Coordinates the two camera users in the app: the in-app QR scanner
/// (mobile_scanner, holds the camera directly) and image_picker (hands the
/// camera to the system camera app).
///
/// The scanner registers the future that completes when its camera session
/// is fully released; image_picker waits for it before opening the camera,
/// so the two never compete for the device.
class CameraGate {
  CameraGate._();

  static Future<void> _released = Future<void>.value();

  /// Registers an in-flight release (e.g. `controller.dispose()`).
  static void track(Future<void> release) {
    _released = release.catchError((Object _) {});
  }

  /// Completes once the last tracked release finished (bounded by [timeout]
  /// so a stuck plugin can never block taking a photo).
  static Future<void> waitUntilReleased({
    Duration timeout = const Duration(seconds: 2),
  }) => _released.timeout(timeout, onTimeout: () {});
}

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import 'camera_gate.dart';

/// A captured photo, already downscaled/compressed for Gemini.
class CapturedImage {
  const CapturedImage({required this.path, required this.bytes});

  /// image_picker's path: a cache file on Android, a blob URL on Web. Only
  /// used as a key / for cleanup; images are always read from [bytes].
  final String path;
  final Uint8List bytes;
}

/// Wraps image_picker with the SPEC §4 preprocessing:
/// max width 1024px, JPEG quality 75.
class ImageCaptureService {
  ImageCaptureService({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  static const double maxWidth = 1024;
  static const int imageQuality = 75;

  final ImagePicker _picker;

  /// Opens the camera (or gallery) and returns the compressed image, or null
  /// if the user cancelled.
  Future<CapturedImage?> capture({
    ImageSource source = ImageSource.camera,
  }) async {
    // Make sure the QR scanner has fully released the camera first.
    await CameraGate.waitUntilReleased();
    final file = await _picker.pickImage(
      source: source,
      maxWidth: maxWidth,
      imageQuality: imageQuality,
      preferredCameraDevice: CameraDevice.rear,
    );
    return file == null ? null : _read(file);
  }

  /// Android may kill the app while the camera activity is open. Call this on
  /// startup of a photo station to recover a photo taken just before that.
  ///
  /// Android only: on Web (and other platforms) there is nothing to recover
  /// and the plugin call is unsupported, so this returns null.
  Future<CapturedImage?> retrieveLostImage() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    final response = await _picker.retrieveLostData();
    if (response.isEmpty) return null;
    final file = response.file ?? response.files?.firstOrNull;
    return file == null ? null : _read(file);
  }

  static Future<CapturedImage> _read(XFile file) async =>
      CapturedImage(path: file.path, bytes: await file.readAsBytes());
}

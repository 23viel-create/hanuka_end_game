import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'gemini_service.dart';
import 'image_capture_service.dart';

/// Factories for the services stations use. Provide a custom instance above
/// the app (e.g. in tests) to replace the camera or Gemini client.
class StationServices {
  const StationServices({
    this.gemini = _defaultGemini,
    this.capture = _defaultCapture,
  });

  final GeminiService Function(String apiKey) gemini;
  final ImageCaptureService Function() capture;

  static GeminiService _defaultGemini(String apiKey) =>
      GeminiService(apiKey: apiKey);
  static ImageCaptureService _defaultCapture() => ImageCaptureService();

  static StationServices of(BuildContext context) =>
      Provider.of<StationServices?>(context, listen: false) ??
      const StationServices();
}

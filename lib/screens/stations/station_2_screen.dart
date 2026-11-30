import 'package:material_ui/material_ui.dart';

import '../../data/station_content.dart';
import '../../widgets/photo_verification_station.dart';

/// Station 2 — AI photo station; content lives in data/station_content.dart.
class Station2Screen extends StatelessWidget {
  const Station2Screen({super.key});

  static const int stationId = 2;

  @override
  Widget build(BuildContext context) =>
      PhotoVerificationStation(content: photoStations[stationId]!);
}

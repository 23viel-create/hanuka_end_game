import 'package:material_ui/material_ui.dart';

import '../../data/station_content.dart';
import '../../widgets/photo_verification_station.dart';

/// Station 4 — AI photo station; content lives in data/station_content.dart.
class Station4Screen extends StatelessWidget {
  const Station4Screen({super.key});

  static const int stationId = 4;

  @override
  Widget build(BuildContext context) =>
      PhotoVerificationStation(content: photoStations[stationId]!);
}

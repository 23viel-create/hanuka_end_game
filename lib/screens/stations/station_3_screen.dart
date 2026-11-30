import 'package:material_ui/material_ui.dart';

import '../../data/station_content.dart';
import '../../widgets/photo_verification_station.dart';

/// Station 3 — AI photo station; content lives in data/station_content.dart.
class Station3Screen extends StatelessWidget {
  const Station3Screen({super.key});

  static const int stationId = 3;

  @override
  Widget build(BuildContext context) =>
      PhotoVerificationStation(content: photoStations[stationId]!);
}

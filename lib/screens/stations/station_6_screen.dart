import 'package:material_ui/material_ui.dart';

import '../../data/station_content.dart';
import '../../widgets/photo_verification_station.dart';

/// Station 6 — AI photo station; content lives in data/station_content.dart.
class Station6Screen extends StatelessWidget {
  const Station6Screen({super.key});

  static const int stationId = 6;

  @override
  Widget build(BuildContext context) =>
      PhotoVerificationStation(content: photoStations[stationId]!);
}

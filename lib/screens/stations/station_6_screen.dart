import 'package:material_ui/material_ui.dart';

import '../../widgets/station_scaffold.dart';

/// Station 6 — placeholder until its content is implemented.
class Station6Screen extends StatelessWidget {
  const Station6Screen({super.key});

  static const int stationId = 6;

  @override
  Widget build(BuildContext context) {
    return const StationScaffold(
      stationId: stationId,
      body: StationPlaceholderBody(stationId: stationId),
    );
  }
}

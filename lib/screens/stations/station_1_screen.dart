import 'package:material_ui/material_ui.dart';

import '../../widgets/station_scaffold.dart';

/// Station 1 — placeholder until its content is implemented.
class Station1Screen extends StatelessWidget {
  const Station1Screen({super.key});

  static const int stationId = 1;

  @override
  Widget build(BuildContext context) {
    return const StationScaffold(
      stationId: stationId,
      body: StationPlaceholderBody(stationId: stationId),
    );
  }
}

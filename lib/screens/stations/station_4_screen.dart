import 'package:material_ui/material_ui.dart';

import '../../widgets/station_scaffold.dart';

/// Station 4 — placeholder until its content is implemented.
class Station4Screen extends StatelessWidget {
  const Station4Screen({super.key});

  static const int stationId = 4;

  @override
  Widget build(BuildContext context) {
    return const StationScaffold(
      stationId: stationId,
      body: StationPlaceholderBody(stationId: stationId),
    );
  }
}

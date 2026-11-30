import 'package:material_ui/material_ui.dart';

import '../../widgets/station_scaffold.dart';

/// Station 2 — placeholder until its content is implemented.
class Station2Screen extends StatelessWidget {
  const Station2Screen({super.key});

  static const int stationId = 2;

  @override
  Widget build(BuildContext context) {
    return const StationScaffold(
      stationId: stationId,
      body: StationPlaceholderBody(stationId: stationId),
    );
  }
}

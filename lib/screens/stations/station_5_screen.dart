import 'package:material_ui/material_ui.dart';

import '../../widgets/station_scaffold.dart';

/// Station 5 — placeholder until its content is implemented.
class Station5Screen extends StatelessWidget {
  const Station5Screen({super.key});

  static const int stationId = 5;

  @override
  Widget build(BuildContext context) {
    return const StationScaffold(
      stationId: stationId,
      body: StationPlaceholderBody(stationId: stationId),
    );
  }
}

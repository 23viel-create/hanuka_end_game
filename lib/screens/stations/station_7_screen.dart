import 'package:material_ui/material_ui.dart';

import '../../widgets/station_scaffold.dart';

/// Station 7 — placeholder until its content is implemented.
class Station7Screen extends StatelessWidget {
  const Station7Screen({super.key});

  static const int stationId = 7;

  @override
  Widget build(BuildContext context) {
    return const StationScaffold(
      stationId: stationId,
      body: StationPlaceholderBody(stationId: stationId),
    );
  }
}

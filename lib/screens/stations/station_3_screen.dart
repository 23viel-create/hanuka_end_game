import 'package:material_ui/material_ui.dart';

import '../../widgets/station_scaffold.dart';

/// Station 3 — placeholder until its content is implemented.
class Station3Screen extends StatelessWidget {
  const Station3Screen({super.key});

  static const int stationId = 3;

  @override
  Widget build(BuildContext context) {
    return const StationScaffold(
      stationId: stationId,
      body: StationPlaceholderBody(stationId: stationId),
    );
  }
}

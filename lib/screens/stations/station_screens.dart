import 'package:material_ui/material_ui.dart';

import 'station_1_screen.dart';
import 'station_2_screen.dart';
import 'station_3_screen.dart';
import 'station_4_screen.dart';
import 'station_5_screen.dart';
import 'station_6_screen.dart';
import 'station_7_screen.dart';

/// Maps a station ID to its screen.
Widget stationScreenFor(int stationId) => switch (stationId) {
  1 => const Station1Screen(),
  2 => const Station2Screen(),
  3 => const Station3Screen(),
  4 => const Station4Screen(),
  5 => const Station5Screen(),
  6 => const Station6Screen(),
  7 => const Station7Screen(),
  _ => throw ArgumentError.value(stationId, 'stationId'),
};

import '../data/station5_riddle.dart';
import '../data/station7_questions.dart';
import '../data/station_content.dart';

/// Display metadata for each station (SPEC §6).
///
/// Players only ever see [title], the station's catchy name: teams visit the
/// stations in a circular order, so numbers like "תחנה 4" would confuse.
/// The numeric [id] stays internal (routing, storage, QR codes) and is shown
/// only in Admin Mode via [adminLabel].
class StationInfo {
  const StationInfo({required this.id, required this.title});

  final int id;

  /// Player-facing name, e.g. "אתגר מקלות הסושי".
  final String title;

  /// Admin-only label with the number, e.g. "אתגר מקלות הסושי (4)".
  String get adminLabel => '$title ($id)';

  static final Map<int, StationInfo> all = {
    1: const StationInfo(id: 1, title: station1Title),
    for (final c in photoStations.values)
      c.id: StationInfo(id: c.id, title: c.title),
    5: const StationInfo(id: 5, title: station5Title),
    7: const StationInfo(id: 7, title: station7Title),
  };

  static StationInfo of(int id) => all[id] ?? StationInfo(id: id, title: '$id');
}

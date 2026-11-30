import '../data/station5_riddle.dart';
import '../data/station7_questions.dart';
import '../data/station_content.dart';

/// Display metadata for each station (SPEC §6).
class StationInfo {
  const StationInfo({required this.id, required this.title});

  final int id;
  final String title;

  /// e.g. "תחנה 3".
  String get label => 'תחנה $id';

  /// e.g. "תחנה 3 – מגדל 44 כוסות" (used for directions).
  String get fullName => '$label – $title';

  static final Map<int, StationInfo> all = {
    1: const StationInfo(id: 1, title: station1Title),
    for (final c in photoStations.values)
      c.id: StationInfo(id: c.id, title: c.title),
    5: const StationInfo(id: 5, title: station5Title),
    7: const StationInfo(id: 7, title: station7Title),
  };

  static StationInfo of(int id) =>
      all[id] ?? StationInfo(id: id, title: 'תחנה $id');
}

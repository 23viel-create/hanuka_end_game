/// Display metadata for each station. Titles/descriptions are placeholders
/// until the station-specific steps are implemented.
class StationInfo {
  const StationInfo({
    required this.id,
    required this.title,
    required this.placeholderDescription,
  });

  final int id;
  final String title;
  final String placeholderDescription;

  static const Map<int, StationInfo> all = {
    1: StationInfo(
      id: 1,
      title: 'תחנה 1',
      placeholderDescription: 'משימת צילום – אימות תמונות באמצעות AI (בקרוב).',
    ),
    2: StationInfo(
      id: 2,
      title: 'תחנה 2',
      placeholderDescription: 'תוכן התחנה ייבנה בשלב הבא.',
    ),
    3: StationInfo(
      id: 3,
      title: 'תחנה 3',
      placeholderDescription: 'תוכן התחנה ייבנה בשלב הבא.',
    ),
    4: StationInfo(
      id: 4,
      title: 'תחנה 4',
      placeholderDescription: 'תוכן התחנה ייבנה בשלב הבא.',
    ),
    5: StationInfo(
      id: 5,
      title: 'תחנה 5 – התחנה האחרונה',
      placeholderDescription: 'סריקת אותיות והרכבת מילת הקבוצה הסודית (בקרוב).',
    ),
    6: StationInfo(
      id: 6,
      title: 'תחנה 6',
      placeholderDescription: 'תוכן התחנה ייבנה בשלב הבא.',
    ),
    7: StationInfo(
      id: 7,
      title: 'תחנה 7',
      placeholderDescription: 'תוכן התחנה ייבנה בשלב הבא.',
    ),
  };

  static StationInfo of(int id) =>
      all[id] ??
      StationInfo(id: id, title: 'תחנה $id', placeholderDescription: '');
}

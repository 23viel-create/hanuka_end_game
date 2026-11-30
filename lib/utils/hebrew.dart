/// Hebrew text helpers shared by stations.
library;

final RegExp _niqqud = RegExp('[֑-ׇ]');
final RegExp _nonLetters = RegExp(r'''[\s"'״׳\-־.,!?]''');

/// Trims and strips niqqud/cantillation, spaces and punctuation so that
/// "חֲנוּכָּה " and "חנוכה" compare equal.
String normalizeHebrew(String input) =>
    input.replaceAll(_niqqud, '').replaceAll(_nonLetters, '').trim();

/// Maps final-form letters to their regular form (ך→כ, ם→מ, ן→נ, ף→פ, ץ→צ).
String baseLetter(String letter) => switch (letter) {
  'ך' => 'כ',
  'ם' => 'מ',
  'ן' => 'נ',
  'ף' => 'פ',
  'ץ' => 'צ',
  _ => letter,
};

/// The first Hebrew letter of [word] after normalization, or null.
String? firstLetter(String word) {
  final n = normalizeHebrew(word);
  return n.isEmpty ? null : baseLetter(String.fromCharCode(n.runes.first));
}

bool startsWithLetter(String word, String letter) =>
    firstLetter(word) == baseLetter(letter);

bool isHebrewWord(String word) {
  final n = normalizeHebrew(word);
  return n.isNotEmpty && RegExp(r'^[א-ת]+$').hasMatch(n);
}

/// The "shamash" letter(s) of [word]: the single middle letter for an
/// odd-length word, or both central letters for an even-length one.
/// חנוכה→{ו}, מכבים→{ב}, מלחמה→{ח}, חשמונאי→{ו}, שלהבת→{ה}.
Set<String> middleLetters(String word) {
  final letters = normalizeHebrew(word).runes.map(String.fromCharCode).toList();
  if (letters.isEmpty) return const {};
  final mid = letters.length ~/ 2;
  return letters.length.isOdd
      ? {baseLetter(letters[mid])}
      : {baseLetter(letters[mid - 1]), baseLetter(letters[mid])};
}

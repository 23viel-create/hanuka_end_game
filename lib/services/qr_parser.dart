import '../state/game_state.dart';
import '../utils/hebrew.dart';

/// Parsed result of a scanned QR payload (SPEC §3, `|` delimited).
sealed class QrPayload {
  const QrPayload();

  /// Parses a raw QR string. Never throws; unknown or malformed input
  /// yields [InvalidQr] with a Hebrew error message.
  static QrPayload parse(String raw) {
    final parts = raw.trim().split('|').map((p) => p.trim()).toList();
    if (parts.isEmpty || parts.first.isEmpty) {
      return const InvalidQr('קוד QR ריק');
    }

    switch (parts.first.toUpperCase()) {
      case 'START':
        if (parts.length < 4) {
          return const InvalidQr('קוד התחלה חסר נתונים');
        }
        final station = int.tryParse(parts[1]);
        if (station == null || !GameState.circularOrder.contains(station)) {
          return InvalidQr('תחנת התחלה לא חוקית: ${parts[1]}');
        }
        // Rejoin the remainder so an API key containing '|' is not truncated.
        final groupWord = parts[2];
        final apiKey = parts.sublist(3).join('|');
        if (groupWord.isEmpty) {
          return const InvalidQr('מילת הקבוצה חסרה');
        }
        // Must be one of the five words; niqqud is tolerated and the
        // canonical spelling is stored.
        final canonicalWord = GameState.groupWords
            .where((w) => w == normalizeHebrew(groupWord))
            .firstOrNull;
        if (canonicalWord == null) {
          return InvalidQr('מילת קבוצה לא מוכרת: $groupWord');
        }
        if (apiKey.isEmpty) {
          return const InvalidQr('מפתח ה-API חסר');
        }
        return StartQr(station, canonicalWord, apiKey);

      case 'GUIDE':
        if (parts.length >= 2 && parts[1].toUpperCase() == 'PASS') {
          return const GuidePassQr();
        }
        return const InvalidQr('קוד מדריך לא מוכר');

      case 'LETTER':
        // Exactly one Hebrew letter (final forms included); niqqud ignored.
        final letter = parts.length < 2 ? '' : normalizeHebrew(parts[1]);
        if (!RegExp(r'^[\u05D0-\u05EA]$').hasMatch(letter)) {
          return const InvalidQr('קוד אות לא חוקי');
        }
        return LetterQr(letter);

      default:
        return const InvalidQr('קוד QR לא מוכר');
    }
  }
}

class StartQr extends QrPayload {
  const StartQr(this.startStation, this.groupWord, this.apiKey);
  final int startStation;
  final String groupWord;
  final String apiKey;
}

class GuidePassQr extends QrPayload {
  const GuidePassQr();
}

class LetterQr extends QrPayload {
  const LetterQr(this.letter);
  final String letter;
}

class InvalidQr extends QrPayload {
  const InvalidQr(this.message);
  final String message;
}

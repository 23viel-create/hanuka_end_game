/// Station 7 — "באנו חושך לגרש" quiz content (SPEC §6).
///
/// HOW TO EDIT:
/// - The image lives at `assets/images/hanukkah_quiz.jpg` (keep the name,
///   or change [station7ImageAsset]). The questions below are visual-memory
///   questions about THIS image: replace them if the image changes.
/// - Edit / add questions below. Each needs exactly 4 options and the
///   0-based index of the correct one. At least [station7QuestionsPerRound]
///   questions are required.
library;

const String station7Title = 'באנו חושך לגרש';
const String station7ImageAsset = 'assets/images/hanukkah_quiz.jpg';

/// Width / height of the image (1200×896). Space is reserved up front so the
/// page doesn't jump when the picture finishes decoding. If you swap in an
/// image with another shape, update this; BoxFit.contain still shows all of
/// it either way.
const double station7ImageAspectRatio = 1200 / 896;
const int station7QuestionsPerRound = 3;
const Duration station7TimePerQuestion = Duration(seconds: 10);

class QuizQuestion {
  const QuizQuestion({
    required this.question,
    required this.options,
    required this.correctIndex,
  });

  /// Validated by test/stations_test.dart (const constructors can't check
  /// list lengths).
  bool get isValid =>
      options.length == 4 && correctIndex >= 0 && correctIndex < 4;

  final String question;
  final List<String> options;
  final int correctIndex;
}

const List<QuizQuestion> station7Questions = [
  QuizQuestion(
    question: 'כמה סופגניות יש על הצלחת הלבנה?',
    options: ['3', '4', '5', '6'],
    correctIndex: 1, // 4
  ),
  QuizQuestion(
    question: 'כמה סביבונים מונחים בקדמת השולחן?',
    options: ['3', '4', '5', '6'],
    correctIndex: 2, // 5
  ),
  QuizQuestion(
    question: 'באיזה צבע הסביבון האמצעי?',
    options: ['כחול', 'אדום', 'ירוק', 'צהוב'],
    correctIndex: 2, // ירוק
  ),
  QuizQuestion(
    question: 'באיזה צבע הנר הכי ימני בחנוכייה?',
    options: ['כחול', 'לבן', 'אדום', 'צהוב'],
    correctIndex: 1, // לבן
  ),
  QuizQuestion(
    question: 'באיזה צבע הנר הכי שמאלי בחנוכייה?',
    options: ['כחול', 'סגול', 'ירוק', 'לבן'],
    correctIndex: 0, // כחול
  ),
  QuizQuestion(
    question: 'אילו שני פריטים מונחים בפינה השמאלית התחתונה של השולחן?',
    options: ['חרב ומגן', 'חרב וקשת', 'שני סביבונים', 'נר וגפרור'],
    correctIndex: 1, // חרב וקשת
  ),
  QuizQuestion(
    question: 'באיזה צד של החלון מופיע הירח?',
    options: ['צד שמאל', 'באמצע ממש', 'צד ימין', 'אין ירח בתמונה'],
    correctIndex: 2, // צד ימין
  ),
  QuizQuestion(
    question: 'באיזה צבע הווילונות שבצידי החלון?',
    options: ['אדום', 'לבן', 'זהב', 'כחול'],
    correctIndex: 3, // כחול
  ),
  QuizQuestion(
    question: 'כמה מטבעות זהב מונחים על השולחן מחוץ לקערה הכחולה?',
    options: ['0', '1', '2', '3'],
    correctIndex: 1, // 1
  ),
  QuizQuestion(
    question: 'באיזה צבע הצלחת שעליה מונחות הסופגניות?',
    options: ['כחול', 'אדום', 'זהב', 'לבן'],
    correctIndex: 3, // לבן
  ),
];

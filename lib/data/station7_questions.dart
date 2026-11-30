/// Station 7 — "באנו חושך לגרש" quiz content (SPEC §6).
///
/// HOW TO EDIT:
/// - Replace the image at `assets/images/hanukkah_quiz.png` (keep the name,
///   or change [station7ImageAsset]).
/// - Edit / add questions below. Each needs exactly 4 options and the
///   0-based index of the correct one. At least [station7QuestionsPerRound]
///   questions are required.
library;

const String station7Title = 'באנו חושך לגרש';
const String station7ImageAsset = 'assets/images/hanukkah_quiz.png';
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
    question: 'כמה נרות מדליקים בלילה השמיני של חנוכה (כולל השמש)?',
    options: ['8', '9', '10', '7'],
    correctIndex: 1,
  ),
  QuizQuestion(
    question: 'כמה ימים דלק פך השמן לפי הסיפור?',
    options: ['שבעה', 'שמונה', 'תשעה', 'יום אחד'],
    correctIndex: 1,
  ),
  QuizQuestion(
    question: 'מי היה אביו של יהודה המכבי?',
    options: ['מתתיהו', 'אהרון', 'שמעון', 'אנטיוכוס'],
    correctIndex: 0,
  ),
  QuizQuestion(
    question: 'מה פירוש המילה "חנוכה"?',
    options: ['ניצחון', 'אור', 'חנוכת המזבח / המקדש', 'חירות'],
    correctIndex: 2,
  ),
  QuizQuestion(
    question: 'אילו אותיות מופיעות על סביבון בארץ ישראל?',
    options: ['נ ג ה ש', 'נ ג ה פ', 'א ב ג ד', 'ח נ ו כ'],
    correctIndex: 1,
  ),
  QuizQuestion(
    question: 'באיזה חודש עברי מתחילה חנוכה?',
    options: ['ניסן', 'טבת', 'כסלו', 'אדר'],
    correctIndex: 2,
  ),
  QuizQuestion(
    question: 'איך נקרא הנר שבעזרתו מדליקים את שאר הנרות?',
    options: ['השמש', 'המאור', 'הנר הראשון', 'השלהבת'],
    correctIndex: 0,
  ),
  QuizQuestion(
    question: 'איזה מאכל מטוגן נהוג במיוחד לאכול בחנוכה?',
    options: ['חמין', 'סופגניות', 'מצות', 'אוזני המן'],
    correctIndex: 1,
  ),
  QuizQuestion(
    question: 'נגד איזה מלך יווני מרדו המכבים?',
    options: ['אלכסנדר מוקדון', 'נבוכדנצר', 'אנטיוכוס', 'כורש'],
    correctIndex: 2,
  ),
  QuizQuestion(
    question: 'כמה נרות מדליקים בסך הכל בכל ימי החנוכה (כולל השמש)?',
    options: ['36', '40', '44', '52'],
    correctIndex: 2,
  ),
];

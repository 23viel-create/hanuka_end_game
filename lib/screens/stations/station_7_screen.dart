import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/station7_questions.dart';
import '../../state/game_state.dart';
import '../../theme.dart';
import '../../widgets/station_scaffold.dart';
import '../../services/feedback_service.dart';

/// Station 7 — באנו חושך לגרש (quiz, no AI).
/// Phase A: study the image. Phase B: 3 random questions in a row, 10s each.
/// A correct answer flashes green (700ms) before the next question; a
/// mistake or timeout shows red feedback and a "חזור לתמונה" button.
class Station7Screen extends StatefulWidget {
  const Station7Screen({
    super.key,
    this.questions = station7Questions,
    this.random,
  });

  static const int stationId = 7;

  final List<QuizQuestion> questions;

  /// Injectable for deterministic tests.
  final Random? random;

  @override
  State<Station7Screen> createState() => _Station7ScreenState();
}

enum _Feedback { none, correct, wrong, timeout }

class _Station7ScreenState extends State<Station7Screen>
    with SingleTickerProviderStateMixin {
  /// How long a correct answer stays green before the next question.
  static const Duration correctPause = Duration(milliseconds: 700);

  static const String wrongMessage =
      'אופס! טעיתם — הסתכלו שוב על התמונה והתחילו מחדש את 3 השאלות';
  static const String timeoutMessage =
      'נגמר הזמן! הסתכלו שוב על התמונה והתחילו מחדש את 3 השאלות';

  late final Random _random = widget.random ?? Random();
  late final AnimationController _timer =
      AnimationController(vsync: this, duration: station7TimePerQuestion)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _onTimeout();
        });

  /// Null while in Phase A.
  List<QuizQuestion>? _round;
  int _index = 0;
  _Feedback _feedback = _Feedback.none;

  /// The option the team tapped for the current question.
  int? _tapped;
  Timer? _advanceTimer;
  bool _done = false;

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _timer.dispose();
    super.dispose();
  }

  void _startQuestions() {
    final pool = [...widget.questions]..shuffle(_random);
    setState(() {
      _round = pool.take(station7QuestionsPerRound).toList();
      _index = 0;
      _feedback = _Feedback.none;
      _tapped = null;
    });
    _timer.forward(from: 0);
  }

  void _answer(int option) {
    final round = _round;
    // Locked while feedback is showing (incl. the 700ms success pause).
    if (round == null || _done || _feedback != _Feedback.none) return;
    _timer.stop();
    final correct = option == round[_index].correctIndex;
    setState(() {
      _tapped = option;
      _feedback = correct ? _Feedback.correct : _Feedback.wrong;
    });
    FeedbackService.play(correct ? FeedbackCue.success : FeedbackCue.error);
    if (correct) _advanceTimer = Timer(correctPause, _advance);
  }

  void _advance() {
    final round = _round;
    if (!mounted || round == null) return;
    if (_index + 1 < round.length) {
      setState(() {
        _index++;
        _feedback = _Feedback.none;
        _tapped = null;
      });
      _timer.forward(from: 0);
    } else {
      _done = true;
      // The Transition screen does the celebrating.
      context.read<GameState>().completeCurrentStation();
    }
  }

  void _onTimeout() {
    if (_round == null || _done || _feedback != _Feedback.none) return;
    FeedbackService.play(FeedbackCue.error);
    setState(() => _feedback = _Feedback.timeout);
  }

  void _backToImage() {
    _advanceTimer?.cancel();
    _timer.stop();
    setState(() {
      _round = null;
      _feedback = _Feedback.none;
      _tapped = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final round = _round;
    return StationScaffold(
      stationId: Station7Screen.stationId,
      body: round == null
          ? _buildPhaseA(context)
          : _buildPhaseB(context, round),
    );
  }

  Widget _buildPhaseA(BuildContext context) {
    // Distinct keys so Phase B doesn't inherit Phase A's scroll offset.
    return ListView(
      key: const ValueKey('phase-a'),
      // No horizontal padding here: the image spans the full screen width.
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      children: [
        // The image comes first so players see it immediately, without
        // scrolling, at any font scale. Full width, BoxFit.contain and no
        // clipping: every detail stays visible for the memory questions.
        AspectRatio(
          key: const ValueKey('station7-image'),
          aspectRatio: station7ImageAspectRatio,
          child: Image.asset(
            station7ImageAsset,
            fit: BoxFit.contain,
            semanticLabel: 'תמונת חנוכה לזיכרון',
            errorBuilder: (_, _, _) => const ColoredBox(
              color: AppColors.blue,
              child: Icon(Icons.image, color: Colors.white, size: 64),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: InstructionCard(
            title: station7Title,
            instructions: [
              'הסתכלו היטב בתמונה וזכרו כמה שיותר פרטים.',
              'כשאתם מוכנים – התחילו. התמונה תיעלם!',
              'ענו נכון על 3 שאלות ברצף, 10 שניות לכל שאלה.',
              'טעות או סוף הזמן – חוזרים לתמונה.',
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FilledButton.icon(
            onPressed: widget.questions.length >= station7QuestionsPerRound
                ? _startQuestions
                : null,
            icon: const Icon(Icons.play_arrow),
            label: const Text('התחל שאלות'),
          ),
        ),
      ],
    );
  }

  Widget _buildPhaseB(BuildContext context, List<QuizQuestion> round) {
    final q = round[_index];
    final textTheme = Theme.of(context).textTheme;
    final failed =
        _feedback == _Feedback.wrong || _feedback == _Feedback.timeout;
    final answeredRight = _index + (_feedback == _Feedback.correct ? 1 : 0);

    return ListView(
      key: ValueKey('phase-b-$_index'),
      padding: const EdgeInsets.all(16),
      children: [
        // Streak: "שאלה X מתוך 3" + one dot per question.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                'שאלה ${_index + 1} מתוך ${round.length}',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            for (var i = 0; i < round.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Icon(
                  i < answeredRight
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  key: ValueKey('streak-$i'),
                  size: 22,
                  color: i < answeredRight
                      ? Colors.green.shade600
                      : Colors.grey,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: _timer,
          builder: (context, _) {
            final total = station7TimePerQuestion.inSeconds;
            final left = (total * (1 - _timer.value)).ceil();
            final urgent = left <= 3;
            return Column(
              children: [
                LinearProgressIndicator(
                  value: 1 - _timer.value,
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(5),
                  color: urgent ? Colors.red : AppColors.gold,
                ),
                const SizedBox(height: 4),
                Text(
                  '$left שניות',
                  style: textTheme.titleLarge?.copyWith(
                    color: urgent ? Colors.red : null,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        if (failed) ...[
          _QuizFailurePanel(
            message: _feedback == _Feedback.timeout
                ? timeoutMessage
                : wrongMessage,
            timeout: _feedback == _Feedback.timeout,
            onBack: _backToImage,
          ),
          const SizedBox(height: 12),
        ],
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              q.question,
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (final (i, option) in q.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _OptionButton(
              key: ValueKey('option-$i'),
              label: option,
              result: _tapped == i
                  ? (_feedback == _Feedback.correct
                        ? _OptionResult.correct
                        : _feedback == _Feedback.wrong
                        ? _OptionResult.wrong
                        : _OptionResult.none)
                  : _OptionResult.none,
              onTap: () => _answer(i),
            ),
          ),
      ],
    );
  }
}

enum _OptionResult { none, correct, wrong }

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    super.key,
    required this.label,
    required this.result,
    required this.onTap,
  });

  final String label;
  final _OptionResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (Color? bg, Color? fg, IconData? icon) = switch (result) {
      _OptionResult.correct => (
        Colors.green.shade600,
        Colors.white,
        Icons.check_circle,
      ),
      _OptionResult.wrong => (Colors.red.shade600, Colors.white, Icons.cancel),
      _OptionResult.none => (null, null, null),
    };
    return FilledButton.tonal(
      style: bg == null
          ? null
          : FilledButton.styleFrom(backgroundColor: bg, foregroundColor: fg),
      onPressed: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon), const SizedBox(width: 8)],
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

class _QuizFailurePanel extends StatelessWidget {
  const _QuizFailurePanel({
    required this.message,
    required this.timeout,
    required this.onBack,
  });

  final String message;
  final bool timeout;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      key: const ValueKey('quiz-failure'),
      margin: EdgeInsets.zero,
      color: Colors.red.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.red.shade600, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  timeout ? Icons.timer_off : Icons.error,
                  color: Colors.red.shade700,
                  size: 30,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: textTheme.titleMedium?.copyWith(
                      color: Colors.red.shade900,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
              ),
              onPressed: onBack,
              icon: const Icon(Icons.image),
              label: const Text('חזור לתמונה'),
            ),
          ],
        ),
      ),
    );
  }
}

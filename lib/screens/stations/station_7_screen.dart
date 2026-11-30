import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/station7_questions.dart';
import '../../state/game_state.dart';
import '../../theme.dart';
import '../../widgets/station_scaffold.dart';

/// Station 7 — באנו חושך לגרש (quiz, no AI).
/// Phase A: study the image. Phase B: 3 random questions in a row, 10s each.
/// Any mistake or timeout sends the team back to Phase A.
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

class _Station7ScreenState extends State<Station7Screen>
    with SingleTickerProviderStateMixin {
  late final Random _random = widget.random ?? Random();
  late final AnimationController _timer =
      AnimationController(vsync: this, duration: station7TimePerQuestion)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _fail('נגמר הזמן!');
        });

  /// Null while in Phase A.
  List<QuizQuestion>? _round;
  int _index = 0;
  bool _done = false;

  @override
  void dispose() {
    _timer.dispose();
    super.dispose();
  }

  void _startQuestions() {
    final pool = [...widget.questions]..shuffle(_random);
    setState(() {
      _round = pool.take(station7QuestionsPerRound).toList();
      _index = 0;
    });
    _timer.forward(from: 0);
  }

  void _answer(int option) {
    final round = _round;
    if (round == null || _done) return;
    if (option != round[_index].correctIndex) {
      _fail('תשובה שגויה!');
      return;
    }
    if (_index + 1 < round.length) {
      setState(() => _index++);
      _timer.forward(from: 0);
    } else {
      _timer.stop();
      _done = true;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('כל הכבוד! גירשתם את החושך!')),
      );
      context.read<GameState>().completeCurrentStation();
    }
  }

  void _fail(String message) {
    if (_round == null || _done) return;
    _timer.stop();
    setState(() => _round = null);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$message חוזרים להסתכל בתמונה ומנסים שוב.'),
          duration: const Duration(seconds: 3),
        ),
      );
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
    return ListView(
      key: ValueKey('phase-b-$_index'),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'שאלה ${_index + 1} מתוך ${round.length}',
          textAlign: TextAlign.center,
          style: textTheme.titleMedium,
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
        const SizedBox(height: 16),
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
            child: FilledButton.tonal(
              key: ValueKey('option-$i'),
              onPressed: () => _answer(i),
              child: Text(option, textAlign: TextAlign.center),
            ),
          ),
      ],
    );
  }
}

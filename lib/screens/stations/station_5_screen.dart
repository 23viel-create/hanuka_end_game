import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/station5_riddle.dart';
import '../../services/qr_parser.dart';
import '../../state/game_state.dart';
import '../../theme.dart';
import '../../utils/hebrew.dart';
import '../../widgets/station_scaffold.dart';
import '../qr_scanner_screen.dart';
import '../../services/feedback_service.dart';

/// Station 5 (FINAL) — חידת השמש והברקודים. Deterministic, no AI:
/// typed word must equal the team's groupWord AND the scanned
/// `LETTER|x` must be the word's middle ("shamash") letter.
class Station5Screen extends StatefulWidget {
  const Station5Screen({super.key});

  static const int stationId = 5;

  static const String guideCallout =
      'עוד לא קיבלתם קלפים? גשו למדריך המרכזי כדי לקבל את חבילת 15 קלפי '
      'האותיות של הקבוצה שלכם';

  /// Pure validation, exposed for tests.
  static String? validateWord(String typed, String groupWord) {
    if (normalizeHebrew(typed).isEmpty) return 'כתבו את המילה הסודית';
    if (normalizeHebrew(typed) != normalizeHebrew(groupWord)) {
      return 'זו לא המילה של הקבוצה שלכם. קראו שוב את החידה.';
    }
    return null;
  }

  static bool isCorrectLetter(String letter, String groupWord) =>
      middleLetters(groupWord).contains(baseLetter(letter.trim()));

  @override
  State<Station5Screen> createState() => _Station5ScreenState();
}

class _Station5ScreenState extends State<Station5Screen> {
  final _controller = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final state = context.read<GameState>();
    final wordError = Station5Screen.validateWord(
      _controller.text,
      state.groupWord,
    );
    if (wordError != null) {
      FeedbackService.play(FeedbackCue.error);
      setState(() => _error = wordError);
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    // The scanner closes on any LETTER card, right or wrong, so teams can't
    // just sweep all 15 cards past the camera.
    final scanned = await scanQr<LetterQr>(
      context,
      title: 'סריקת אות',
      instructions: 'סרקו את כרטיס האות שבחרתם',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (scanned == null) return;
    if (Station5Screen.isCorrectLetter(scanned.letter, state.groupWord)) {
      await state.completeCurrentStation();
    } else {
      FeedbackService.play(FeedbackCue.error);
      setState(
        () => _error =
            'האות ${scanned.letter} אינה האות הנכונה. חשבו שוב על הרמז...',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final groupWord = context.select<GameState, String>((s) => s.groupWord);
    final body = station5Riddle.replaceAll(station5Hint, '').trimRight();

    return StationScaffold(
      stationId: Station5Screen.stationId,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // First thing on screen: get the letter cards from the guide.
          Card(
            key: const ValueKey('station5-guide-callout'),
            margin: EdgeInsets.zero,
            color: AppColors.gold,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.support_agent,
                    size: 32,
                    color: AppColors.ink,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      Station5Screen.guideCallout,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    station5Title,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.blue,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(body, style: textTheme.bodyLarge?.copyWith(height: 1.5)),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.gold, width: 2),
                    ),
                    child: Text(
                      station5Hint,
                      textAlign: TextAlign.center,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const InstructionCard(
            title: 'שלבי משימת הגמר',
            steps: [
              'קבלו מהמדריך המרכזי את חבילת 15 קלפי האותיות.',
              'הרכיבו מהקלפים מילה סודית מתוך הסיפור והקלידו אותה כאן.',
              'לחצו "סרוק את הברקוד" וסרקו את הקלף הנכון – זכרו את השמש!',
            ],
          ),
          const SizedBox(height: 16),
          if (groupWord.isEmpty)
            Text(
              'לא הוגדרה מילת קבוצה. פנו למדריך.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          TextField(
            controller: _controller,
            enabled: !_busy,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'המילה הסודית',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _scan(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _scan,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('סרוק את הברקוד'),
          ),
        ],
      ),
    );
  }
}

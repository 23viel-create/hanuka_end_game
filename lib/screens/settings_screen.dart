import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/station_info.dart';
import '../services/gemini_service.dart';
import '../state/game_state.dart';
import '../theme.dart';
import '../widgets/race_timer.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final adminMode = context.select<GameState, bool>((s) => s.adminMode);
    return Scaffold(
      appBar: AppBar(title: const Text('הגדרות')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _FontSizeCard(),
            const SizedBox(height: 16),
            if (adminMode) const _AdminPanel() else const _AdminLoginCard(),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Font size
// -----------------------------------------------------------------------------

class _FontSizeCard extends StatelessWidget {
  const _FontSizeCard();

  static const double _step = 0.05;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();
    final scale = state.fontScale;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('גודל גופן', style: textTheme.titleLarge),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: 'הקטנת גופן',
                  onPressed: scale > GameState.minFontScale
                      ? () => state.setFontScale(scale - _step)
                      : null,
                  icon: const Icon(Icons.text_decrease),
                ),
                Expanded(
                  child: Slider(
                    value: scale,
                    min: GameState.minFontScale,
                    max: GameState.maxFontScale,
                    divisions:
                        ((GameState.maxFontScale - GameState.minFontScale) /
                                _step)
                            .round(),
                    label: '${(scale * 100).round()}%',
                    onChanged: state.setFontScale,
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'הגדלת גופן',
                  onPressed: scale < GameState.maxFontScale
                      ? () => state.setFontScale(scale + _step)
                      : null,
                  icon: const Icon(Icons.text_increase),
                ),
              ],
            ),
            Text(
              '${(scale * 100).round()}%',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.black12),
              ),
              child: const Text('תצוגה מקדימה: נס גדול היה פה!'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: scale == GameState.defaultFontScale
                  ? null
                  : () => state.setFontScale(GameState.defaultFontScale),
              child: const Text('איפוס לגודל ברירת מחדל'),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Admin login
// -----------------------------------------------------------------------------

class _AdminLoginCard extends StatelessWidget {
  const _AdminLoginCard();

  Future<void> _promptPin(BuildContext context) async {
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => const _PinDialog(),
    );
    if (pin == null || !context.mounted) return;
    final ok = context.read<GameState>().unlockAdmin(pin);
    if (!ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('קוד שגוי')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.lock),
        title: const Text('מצב מנהל'),
        subtitle: const Text('למדריכים בלבד'),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => _promptPin(context),
      ),
    );
  }
}

class _PinDialog extends StatefulWidget {
  const _PinDialog();

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('כניסת מנהל'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: true,
        keyboardType: TextInputType.number,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        decoration: const InputDecoration(
          labelText: 'קוד PIN',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('ביטול'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('כניסה'),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Admin panel
// -----------------------------------------------------------------------------

class _AdminPanel extends StatelessWidget {
  const _AdminPanel();

  /// Runs an admin action, then returns to the root so the resulting screen
  /// (station / victory / start) is visible immediately.
  static Future<void> _actAndReturn(
    BuildContext context,
    Future<void> Function(GameState s) action,
  ) async {
    final navigator = Navigator.of(context);
    await action(context.read<GameState>());
    navigator.popUntil((r) => r.isFirst);
  }

  static Future<bool> _confirm(BuildContext context, String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('אישור'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('ביטול'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('אישור'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();
    final textTheme = Theme.of(context).textTheme;
    final hasStarted = state.hasStarted;

    return Card(
      color: const Color(0xFFFFF8E1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.admin_panel_settings, color: AppColors.blue),
                const SizedBox(width: 8),
                Expanded(child: Text('מצב מנהל', style: textTheme.titleLarge)),
                TextButton.icon(
                  onPressed: state.lockAdmin,
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('יציאה'),
                ),
              ],
            ),
            const Divider(),

            // --- Status -----------------------------------------------------
            _sectionTitle(context, 'מצב נוכחי'),
            _StatusTable(state: state),
            const SizedBox(height: 16),

            // --- Jump to station -------------------------------------------
            _sectionTitle(context, 'קפיצה לתחנה'),
            Text(
              hasStarted ? 'לפי מסלול הקבוצה (המספר הקטן = שלב):' : 'אין קבוצה פעילה – קפיצה תיצור קבוצת בדיקה שמתחילה בתחנה שנבחרה.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, id)
                    in (hasStarted ? state.route : const [1, 2, 3, 4, 5, 6, 7])
                        .indexed)
                  ChoiceChip(
                    label: Text(
                      hasStarted
                          ? '${StationInfo.of(id).adminLabel}  ·  ${i + 1}'
                          : StationInfo.of(id).adminLabel,
                    ),
                    selected: state.currentStation == id,
                    onSelected: (_) =>
                        _actAndReturn(context, (s) => s.adminJumpToStation(id)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.qr_code_scanner, size: 18),
                  label: const Text('מסך פתיחה'),
                  onPressed: () =>
                      _actAndReturn(context, (s) => s.adminShowStartScreen()),
                ),
                ActionChip(
                  avatar: const Icon(Icons.flag_outlined, size: 18),
                  label: const Text('מסך "מוכנים"'),
                  onPressed: () =>
                      _actAndReturn(context, (s) => s.adminShowReady()),
                ),
                ActionChip(
                  avatar: const Icon(Icons.directions_run, size: 18),
                  label: const Text('רוצו למדריך'),
                  onPressed: () =>
                      _actAndReturn(context, (s) => s.adminShowRunToGuide()),
                ),
                ActionChip(
                  avatar: const Icon(Icons.emoji_events_outlined, size: 18),
                  label: const Text('מסך ניצחון'),
                  onPressed: () =>
                      _actAndReturn(context, (s) => s.adminFinishGame()),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // --- Step controls ---------------------------------------------
            _sectionTitle(context, 'שליטה בהתקדמות'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed:
                      hasStarted &&
                          state.raceStarted &&
                          (state.isFinished ||
                              state.stationCompleted ||
                              state.currentStepIndex > 0)
                      ? () =>
                            _actAndReturn(context, (s) => s.adminPreviousStep())
                      : null,
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('שלב קודם'),
                ),
                OutlinedButton.icon(
                  // Only where a GUIDE|PASS does something: on a station, or
                  // on the Run-to-guide screen (stops the clock).
                  onPressed: state.guidePassApplies
                      ? () => _actAndReturn(
                          context,
                          (s) => s.adminSimulateGuidePass(),
                        )
                      : null,
                  icon: const Icon(Icons.verified_user_outlined),
                  label: const Text('סימולציית אישור מדריך'),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // --- Team config -----------------------------------------------
            _sectionTitle(context, 'נתוני קבוצה'),
            _TeamEditor(
              // Rebuild the editor's controllers when team data changes.
              key: ValueKey(
                '${state.startStation}|${state.groupWord}|${state.apiKey}',
              ),
              state: state,
            ),
            const SizedBox(height: 16),

            const SizedBox(height: 8),
            _ApiKeyCheckButton(apiKey: state.apiKey),
            const SizedBox(height: 16),

            // --- Data ------------------------------------------------------
            _sectionTitle(context, 'נתונים'),
            OutlinedButton.icon(
              onPressed:
                  state.station1Photos.isEmpty && state.station1Status.isEmpty
                  ? null
                  : () async {
                      if (await _confirm(
                            context,
                            'למחוק את התמונות והסטטוס של תחנה 1?',
                          ) &&
                          context.mounted) {
                        await context.read<GameState>().clearStation1Progress();
                      }
                    },
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('ניקוי התקדמות תחנה 1'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () async {
                if (await _confirm(
                      context,
                      'לאפס את ההתקדמות? כל ההתקדמות ונתוני הקבוצה יימחקו.',
                    ) &&
                    context.mounted) {
                  await _actAndReturn(context, (s) => s.adminResetGame());
                }
              },
              icon: const Icon(Icons.restart_alt),
              label: const Text('איפוס התקדמות'),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _sectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.bold, color: AppColors.blue),
    ),
  );
}

class _StatusTable extends StatefulWidget {
  const _StatusTable({required this.state});

  final GameState state;

  @override
  State<_StatusTable> createState() => _StatusTableState();
}

class _StatusTableState extends State<_StatusTable> {
  bool _showKey = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final current = s.currentStation;
    final key = s.apiKey;
    final maskedKey = key.isEmpty
        ? '—'
        : _showKey
        ? key
        : '${key.substring(0, key.length.clamp(0, 6))}••••••';

    final rows = <(String, String)>[
      ('תחנת התחלה', s.startStation?.toString() ?? '—'),
      ('מסלול', s.route.isEmpty ? '—' : s.route.join(' ← ')),
      ('שלב נוכחי', '${s.currentStepIndex} (${s.currentStepIndex + 1}/7)'),
      (
        'תחנה נוכחית',
        current == null ? '—' : StationInfo.of(current).adminLabel,
      ),
      ('מסך נוכחי', _phaseLabel(s.phase)),
      (
        'זמן מרוץ',
        s.raceElapsed == null
            ? 'לא התחיל'
            : formatRaceTime(s.raceElapsed!) + (s.isFinished ? ' (סופי)' : ''),
      ),
      ('מילת קבוצה', s.groupWord.isEmpty ? '—' : s.groupWord),
      ('תמונות תחנה 1', '${s.station1Photos.length}'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, value) in rows) _row(label, Text(value)),
        _row(
          'מפתח API',
          Row(
            children: [
              Expanded(
                child: Text(
                  maskedKey,
                  textDirection: TextDirection.ltr,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (key.isNotEmpty)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: _showKey ? 'הסתרה' : 'הצגה',
                  onPressed: () => setState(() => _showKey = !_showKey),
                  icon: Icon(
                    _showKey ? Icons.visibility_off : Icons.visibility,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  static String _phaseLabel(GamePhase phase) => switch (phase) {
    GamePhase.notStarted => 'פתיחה (סריקה)',
    GamePhase.ready => 'מוכנים',
    GamePhase.station => 'תחנה',
    GamePhase.transition => 'מעבר בין תחנות',
    GamePhase.runToGuide => 'רוצו למדריך',
    GamePhase.victory => 'ניצחון',
  };

  Widget _row(String label, Widget value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(child: value),
      ],
    ),
  );
}

class _TeamEditor extends StatefulWidget {
  const _TeamEditor({super.key, required this.state});

  final GameState state;

  @override
  State<_TeamEditor> createState() => _TeamEditorState();
}

class _TeamEditorState extends State<_TeamEditor> {
  late int _start = widget.state.startStation ?? GameState.circularOrder.first;
  late String _word = widget.state.groupWord.isNotEmpty
      ? widget.state.groupWord
      : GameState.groupWords.first;
  late final _key = TextEditingController(text: widget.state.apiKey);

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final state = context.read<GameState>();
    final messenger = ScaffoldMessenger.of(context);
    if (state.hasStarted) {
      // Changing the start station re-routes the team; keep the same step.
      await state.adminUpdateTeam(
        startStation: _start,
        groupWord: _word,
        apiKey: _key.text.trim(),
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('נתוני הקבוצה עודכנו')),
      );
    } else {
      final navigator = Navigator.of(context);
      await state.startGame(
        startStation: _start,
        groupWord: _word,
        apiKey: _key.text.trim(),
      );
      navigator.popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasStarted = widget.state.hasStarted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<int>(
          // Long station names must shrink, not overflow, on small phones.
          isExpanded: true,
          initialValue: _start,
          decoration: const InputDecoration(
            labelText: 'תחנת התחלה',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final id in GameState.circularOrder)
              DropdownMenuItem(
                value: id,
                child: Text(
                  StationInfo.of(id).adminLabel,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => setState(() => _start = v ?? _start),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _word,
          decoration: const InputDecoration(
            labelText: 'מילת קבוצה (לתחנה 5)',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final w in {...GameState.groupWords, _word})
              DropdownMenuItem(value: w, child: Text(w)),
          ],
          onChanged: (v) => setState(() => _word = v ?? _word),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _key,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(
            labelText: 'מפתח Gemini API',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: _save,
          icon: Icon(hasStarted ? Icons.save : Icons.play_arrow),
          label: Text(
            hasStarted ? 'שמירת נתוני קבוצה' : 'התחלת משחק עם נתונים אלה',
          ),
        ),
      ],
    );
  }
}

/// Admin diagnostic: verifies the team's Gemini API key with a tiny request.
class _ApiKeyCheckButton extends StatefulWidget {
  const _ApiKeyCheckButton({required this.apiKey});

  final String apiKey;

  @override
  State<_ApiKeyCheckButton> createState() => _ApiKeyCheckButtonState();
}

class _ApiKeyCheckButtonState extends State<_ApiKeyCheckButton> {
  bool _busy = false;
  String? _result;
  bool _ok = false;

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _result = null;
    });
    final service = GeminiService(apiKey: widget.apiKey, maxAttempts: 1);
    try {
      await service.checkApiKey();
      _ok = true;
      _result = 'המפתח תקין והשירות זמין';
    } on GeminiException catch (e) {
      _ok = false;
      _result = '${e.messageHe}\n${e.details ?? ''}'.trim();
    } finally {
      service.close();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: _busy || widget.apiKey.isEmpty ? null : _check,
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.network_check),
          label: const Text('בדיקת מפתח Gemini'),
        ),
        if (_result != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _result!,
              style: TextStyle(
                color: _ok ? Colors.green.shade800 : Colors.red.shade800,
              ),
            ),
          ),
      ],
    );
  }
}

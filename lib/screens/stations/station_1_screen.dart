import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/station_content.dart';
import '../../services/gemini_service.dart';
import '../../services/image_capture_service.dart';
import '../../services/station_services.dart';
import '../../state/game_state.dart';
import '../../theme.dart';
import '../../utils/hebrew.dart';
import '../../widgets/station_scaffold.dart';
import '../../widgets/verification_feedback.dart';
import '../../services/feedback_service.dart';

/// Station 1 — צייד האותיות: one photo + Hebrew word per letter of
/// "חנוכה". Each slot's word and status are persisted in [GameState]; the
/// photo itself lives in [GameState.photoStore] (files on Android, memory on
/// Web) and is always shown from bytes (Image.memory), so no `dart:io`.
class Station1Screen extends StatefulWidget {
  const Station1Screen({super.key});

  static const int stationId = 1;
  static const String statusPassed = 'passed';
  static const String statusFailed = 'failed';

  @override
  State<Station1Screen> createState() => _Station1ScreenState();
}

class _Station1ScreenState extends State<Station1Screen> {
  late final StationServices _services = StationServices.of(context);
  late final ImageCaptureService _capture = _services.capture();
  GeminiService? _gemini;

  /// Photo bytes cached in memory (loaded lazily from the persisted path).
  final Map<String, Uint8List> _bytes = {};
  final Map<String, TextEditingController> _words = {};
  final Set<String> _verifying = {};

  /// Latest failure reason per slot (session only; persisted status is
  /// enough to show a generic message after a restart).
  final Map<String, String> _reasons = {};

  @override
  void initState() {
    super.initState();
    final state = context.read<GameState>();
    for (final letter in station1Letters) {
      _words[letter] = TextEditingController(
        text: state.station1Words[letter] ?? '',
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadStoredPhotos();
      await _recoverLostPhoto();
    });
  }

  /// Loads the bytes of each slot's stored photo. A photo that is gone
  /// (Web after a page reload, or a deleted file) is dropped for slots that
  /// aren't approved yet, so the team simply takes it again; approved
  /// letters stay approved.
  Future<void> _loadStoredPhotos() async {
    final state = _state;
    for (final letter in station1Letters) {
      final key = state.station1Photos[letter];
      if (key == null || _bytes.containsKey(letter)) continue;
      Uint8List? bytes;
      try {
        bytes = await state.photoStore.read(key);
      } catch (_) {
        bytes = null;
      }
      if (bytes != null) {
        _bytes[letter] = bytes;
      } else if (state.station1Status[letter] != Station1Screen.statusPassed) {
        await state.setStation1Photo(letter, null);
        await state.setStation1Status(letter, null);
      }
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final c in _words.values) {
      c.dispose();
    }
    _gemini?.close();
    super.dispose();
  }

  GameState get _state => context.read<GameState>();

  /// Recreated if an admin changes the API key while on this station.
  GeminiService get _service {
    final key = _state.apiKey;
    if (_gemini?.apiKey != key) {
      _gemini?.close();
      _gemini = _services.gemini(key);
    }
    return _gemini!;
  }

  /// If Android killed the app while the camera was open, attach the
  /// recovered photo to the slot that was being captured. (A no-op on Web,
  /// see ImageCaptureService.retrieveLostImage.)
  Future<void> _recoverLostPhoto() async {
    final slot = _state.station1PendingSlot;
    if (slot == null) return;
    try {
      final lost = await _capture.retrieveLostImage();
      if (lost != null && mounted) await _storePhoto(slot, lost);
    } catch (_) {
      // Nothing to recover.
    } finally {
      await _state.setStation1PendingSlot(null);
    }
  }

  /// Copies the photo into the photo store (out of image_picker's evictable
  /// cache on Android; into session memory on Web), replacing the slot's
  /// previous photo, and records it.
  Future<void> _storePhoto(String letter, CapturedImage image) async {
    final state = _state;
    _bytes[letter] = image.bytes;
    _reasons.remove(letter);
    String path;
    try {
      path = await state.photoStore.save(
        letter,
        image.bytes,
        replacing: state.station1Photos[letter],
        sourcePath: image.path,
      );
    } catch (e) {
      // Storage failure: keep playing with the in-memory bytes.
      debugPrint('Could not persist Station 1 photo: $e');
      path = image.path;
    }
    await state.setStation1Photo(letter, path);
    await state.setStation1Status(letter, null);
  }

  Future<void> _takePhoto(String letter) async {
    final state = _state;
    await state.setStation1PendingSlot(letter);
    CapturedImage? image;
    try {
      image = await _capture.capture();
    } catch (_) {
      if (mounted) {
        setState(
          () => _reasons[letter] =
              'לא ניתן לפתוח את המצלמה. ודאו שיש הרשאה למצלמה ונסו שוב.',
        );
      }
    } finally {
      await state.setStation1PendingSlot(null);
    }
    if (image == null || !mounted) return;
    await _storePhoto(letter, image);
    if (mounted) setState(() {});
  }

  Future<Uint8List?> _photoBytes(String letter) async {
    final cached = _bytes[letter];
    if (cached != null) return cached;
    final key = _state.station1Photos[letter];
    if (key == null) return null;
    final bytes = await _state.photoStore.read(key);
    if (bytes != null) _bytes[letter] = bytes;
    return bytes;
  }

  Future<void> _verify(String letter) async {
    final state = _state;
    final word = _words[letter]!.text.trim();
    await state.setStation1Word(letter, word);

    // Deterministic pre-checks save a Gemini call (and quota).
    final String? localError;
    if (word.isEmpty) {
      localError = 'כתבו מה צילמתם';
    } else if (!isHebrewWord(word)) {
      localError = 'כתבו את שם החפץ בעברית';
    } else if (!startsWithLetter(word, letter)) {
      localError = 'המילה "$word" לא מתחילה באות $letter';
    } else {
      localError = null;
    }
    final bytes = await _photoBytes(letter);
    if (!mounted) return;
    if (localError != null || bytes == null) {
      setState(() => _reasons[letter] = localError ?? 'צלמו תמונה קודם');
      FeedbackService.play(FeedbackCue.error);
      await state.setStation1Status(letter, Station1Screen.statusFailed);
      return;
    }

    setState(() {
      _verifying.add(letter);
      _reasons.remove(letter);
    });
    String status;
    String? reason;
    try {
      final verdict = await _service.verifyImage(
        image: bytes,
        task: station1AiTask(letter: letter, word: word),
      );
      status = verdict.passed
          ? Station1Screen.statusPassed
          : Station1Screen.statusFailed;
      reason = verdict.passed
          ? null
          : (verdict.reason.isNotEmpty ? verdict.reason : 'התמונה לא אושרה');
    } on GeminiException catch (e) {
      status = Station1Screen.statusFailed;
      reason = e.messageHe;
    }
    FeedbackService.play(
      status == Station1Screen.statusPassed
          ? FeedbackCue.success
          : FeedbackCue.error,
    );
    await state.setStation1Status(letter, status);
    if (!mounted) return;
    setState(() {
      _verifying.remove(letter);
      if (reason != null) _reasons[letter] = reason;
    });
    // Fifth letter approved → straight to the Transition screen.
    final allPassed = station1Letters.every(
      (l) => state.station1Status[l] == Station1Screen.statusPassed,
    );
    if (allPassed) await state.completeCurrentStation();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();
    final statuses = state.station1Status;
    final passedCount = station1Letters
        .where((l) => statuses[l] == Station1Screen.statusPassed)
        .length;
    final allPassed = passedCount == station1Letters.length;

    return StationScaffold(
      stationId: Station1Screen.stationId,
      showGuideButton: !allPassed,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const InstructionCard(
            title: station1Title,
            instructions: station1Instructions,
          ),
          const SizedBox(height: 12),
          Text(
            'אושרו $passedCount מתוך ${station1Letters.length}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          for (final letter in station1Letters) ...[
            _LetterSlot(
              letter: letter,
              controller: _words[letter]!,
              photoPath: state.station1Photos[letter],
              photoBytes: _bytes[letter],
              status: statuses[letter],
              reason: _reasons[letter],
              verifying: _verifying.contains(letter),
              onCapture: () => _takePhoto(letter),
              onVerify: () => _verify(letter),
              onWordChanged: (w) => state.setStation1Word(letter, w),
            ),
            const SizedBox(height: 12),
          ],
          if (allPassed)
            SuccessPanel(
              message: 'כל הכבוד! מצאתם את כל אותיות חנוכה.',
              onContinue: state.completeCurrentStation,
            ),
        ],
      ),
    );
  }
}

class _LetterSlot extends StatelessWidget {
  const _LetterSlot({
    required this.letter,
    required this.controller,
    required this.photoPath,
    required this.photoBytes,
    required this.status,
    required this.reason,
    required this.verifying,
    required this.onCapture,
    required this.onVerify,
    required this.onWordChanged,
  });

  final String letter;
  final TextEditingController controller;
  final String? photoPath;
  final Uint8List? photoBytes;
  final String? status;
  final String? reason;
  final bool verifying;
  final VoidCallback onCapture;
  final VoidCallback onVerify;
  final ValueChanged<String> onWordChanged;

  @override
  Widget build(BuildContext context) {
    final passed = status == Station1Screen.statusPassed;
    final failed = status == Station1Screen.statusFailed || reason != null;
    final hasPhoto = photoBytes != null;
    final scheme = Theme.of(context).colorScheme;
    final locked = passed || verifying;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: passed
              ? Colors.green
              : failed
              ? scheme.error
              : Colors.transparent,
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: passed ? Colors.green : AppColors.blue,
                  child: Text(
                    letter,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _Thumbnail(
                  hasStoredPhoto: photoPath != null,
                  bytes: photoBytes,
                  onTap: locked ? null : onCapture,
                ),
                const Spacer(),
                if (passed)
                  const Padding(
                    padding: EdgeInsetsDirectional.only(start: 8),
                    child: Icon(Icons.check_circle, color: Colors.green),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              enabled: !locked,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'שם החפץ (מתחיל ב-$letter)',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: onWordChanged,
              onSubmitted: (_) {
                if (hasPhoto && !locked) onVerify();
              },
            ),
            if (verifying)
              const VerifyingIndicator()
            else if (!passed) ...[
              const SizedBox(height: 8),
              if (failed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    reason ?? 'לא אושר – נסו שוב',
                    style: TextStyle(color: scheme.error),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onCapture,
                      icon: const Icon(Icons.photo_camera),
                      label: Text(hasPhoto ? 'צילום מחדש' : 'צילום'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: hasPhoto ? onVerify : null,
                      icon: Icon(failed ? Icons.refresh : Icons.check),
                      label: Text(failed ? 'נסה שוב' : 'בדיקה'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.hasStoredPhoto,
    required this.bytes,
    this.onTap,
  });

  /// A photo was saved but its bytes aren't loaded (yet / anymore).
  final bool hasStoredPhoto;
  final Uint8List? bytes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const size = 64.0;
    Widget child;
    if (bytes != null) {
      child = Image.memory(
        bytes!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
      );
    } else if (hasStoredPhoto) {
      child = const Icon(Icons.photo);
    } else {
      child = const Icon(Icons.add_a_photo);
    }
    return Material(
      color: Colors.black12,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(dimension: size, child: child),
      ),
    );
  }
}

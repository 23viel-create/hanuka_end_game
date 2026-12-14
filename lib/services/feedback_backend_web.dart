import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'feedback_service.dart';

/// Picked by the conditional import in feedback_service.dart on the web.
FeedbackBackend createFeedbackBackend() => WebFeedbackBackend();

/// One synthesized note: frequency (Hz), start offset and length (seconds).
typedef _Note = ({double hz, double at, double len});

/// Web: Web Audio tones (no audio files) + navigator.vibrate.
class WebFeedbackBackend implements FeedbackBackend {
  web.AudioContext? _ctx;

  /// Mobile browsers only let an AudioContext start/resume inside a user
  /// gesture. Called from a global pointer-up listener (see main.dart) and
  /// from the race / scan buttons.
  @override
  void unlock() {
    try {
      final ctx = _ctx ??= web.AudioContext();
      if (ctx.state != 'running') {
        ctx.resume();
        // iOS Safari only really unlocks after something is played inside
        // the gesture: a silent 1-sample blip does it.
        _note(ctx, 440, 0, 0.001, gain: 0.0001);
      }
    } catch (_) {
      // No Web Audio (very old browser): stay silent.
    }
  }

  @override
  void play(FeedbackCue cue) {
    _vibrate(switch (cue) {
      FeedbackCue.scan => const [40],
      FeedbackCue.success => const [40, 60, 40],
      FeedbackCue.error => const [150, 80, 150],
      FeedbackCue.victory => const [80, 60, 80, 60, 250],
    });

    final ctx = _ctx;
    // Not unlocked by a gesture yet → the browser would refuse; skip.
    if (ctx == null) return;
    if (ctx.state != 'running') ctx.resume();

    switch (cue) {
      case FeedbackCue.scan:
        _melody(
          ctx,
          const [
            (hz: 1046.5, at: 0, len: 0.07), // C6
            (hz: 1568.0, at: 0.07, len: 0.09), // G6
          ],
          type: 'square',
          gain: 0.08,
        );
      case FeedbackCue.success:
        _melody(
          ctx,
          const [
            (hz: 523.25, at: 0, len: 0.10), // C5
            (hz: 659.25, at: 0.09, len: 0.10), // E5
            (hz: 783.99, at: 0.18, len: 0.20), // G5
          ],
          type: 'triangle',
          gain: 0.22,
        );
      case FeedbackCue.error:
        _melody(
          ctx,
          const [
            (hz: 220.0, at: 0, len: 0.16),
            (hz: 164.8, at: 0.17, len: 0.28),
          ],
          type: 'sawtooth',
          gain: 0.10,
        );
      case FeedbackCue.victory:
        _melody(
          ctx,
          const [
            (hz: 392.0, at: 0, len: 0.12), // G4
            (hz: 523.25, at: 0.12, len: 0.12), // C5
            (hz: 659.25, at: 0.24, len: 0.12), // E5
            (hz: 783.99, at: 0.36, len: 0.22), // G5
            (hz: 659.25, at: 0.60, len: 0.12), // E5
            (hz: 1046.5, at: 0.72, len: 0.55), // C6
          ],
          type: 'triangle',
          gain: 0.24,
        );
    }
  }

  void _melody(
    web.AudioContext ctx,
    List<_Note> notes, {
    required String type,
    required double gain,
  }) {
    for (final n in notes) {
      _note(ctx, n.hz, n.at, n.len, type: type, gain: gain);
    }
  }

  /// A short enveloped tone (fast attack, exponential decay, no clicks).
  void _note(
    web.AudioContext ctx,
    double hz,
    double at,
    double len, {
    String type = 'sine',
    double gain = 0.2,
  }) {
    final t0 = ctx.currentTime + at;
    final osc = ctx.createOscillator()..type = type;
    osc.frequency.setValueAtTime(hz, t0);
    final amp = ctx.createGain();
    amp.gain
      ..setValueAtTime(0.0001, t0)
      ..exponentialRampToValueAtTime(gain, t0 + 0.012)
      ..exponentialRampToValueAtTime(0.0001, t0 + len);
    osc.connect(amp);
    amp.connect(ctx.destination);
    osc.start(t0);
    osc.stop(t0 + len + 0.03);
  }

  /// Android Chrome vibrates; iOS Safari has no Vibration API, so this is
  /// feature-detected and any error is swallowed.
  void _vibrate(List<int> pattern) {
    try {
      final navigator = web.window.navigator;
      if (!(navigator as JSObject).has('vibrate')) return;
      navigator.vibrate(pattern.map((ms) => ms.toJS).toList().toJS);
    } catch (_) {
      // Unsupported or blocked (e.g. no user gesture yet): ignore.
    }
  }
}

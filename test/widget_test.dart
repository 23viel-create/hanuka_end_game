import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/services/qr_parser.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('route', () {
    test('wraps around the circular order and ends at station 5', () {
      expect(GameState.routeFor(4), [4, 1, 2, 7, 3, 6, 5]);
      expect(GameState.routeFor(2), [2, 7, 3, 6, 4, 1, 5]);
      expect(GameState.routeFor(6), [6, 4, 1, 2, 7, 3, 5]);
      expect(GameState.routeFor(null), isEmpty);
      expect(GameState.routeFor(5), isEmpty);
    });
  });

  group('GameState', () {
    test('full flow: ready → stations ⇄ transitions → run → victory', () async {
      var now = DateTime(2026, 12, 14, 17);
      final s = await GameState.load(clock: () => now);
      expect(s.phase, GamePhase.notStarted);
      await s.startGame(startStation: 7, groupWord: 'נס', apiKey: 'k');
      expect(s.phase, GamePhase.ready);
      expect(s.raceElapsed, isNull);
      expect(s.currentStation, 7);

      await s.startRace();
      expect(s.phase, GamePhase.station);
      for (var i = 0; i < 6; i++) {
        now = now.add(const Duration(minutes: 5));
        await s.completeCurrentStation();
        expect(s.phase, GamePhase.transition);
        expect(s.currentStepIndex, i, reason: 'step advances only on continue');
        await s.continueToNextStation();
        expect(s.currentStepIndex, i + 1);
      }
      expect(s.currentStation, 5);
      expect(s.isOnFinalStation, isTrue);

      // Final station → run to the guide; the clock keeps running.
      await s.completeCurrentStation();
      expect(s.phase, GamePhase.runToGuide);
      expect(s.isFinished, isFalse);
      now = now.add(const Duration(minutes: 2, seconds: 7));
      expect(s.raceElapsed, const Duration(minutes: 32, seconds: 7));

      // Guide scan stops it.
      await s.applyGuidePass();
      expect(s.phase, GamePhase.victory);
      expect(s.isFinished, isTrue);
      now = now.add(const Duration(hours: 3)); // frozen from here on
      expect(s.raceElapsed, const Duration(minutes: 32, seconds: 7));

      final reloaded = await GameState.load(clock: () => now);
      expect(reloaded.phase, GamePhase.victory);
      expect(reloaded.startStation, 7);
      expect(reloaded.groupWord, 'נס');
      expect(reloaded.raceElapsed, const Duration(minutes: 32, seconds: 7));
    });

    test('race clock survives an app restart (epoch based)', () async {
      var now = DateTime(2026, 12, 14, 17);
      final s = await GameState.load(clock: () => now);
      await s.startGame(startStation: 4, groupWord: 'חנוכה', apiKey: 'k');
      await s.startRace();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('raceStartTimeMs'), now.millisecondsSinceEpoch);

      // "Close" the app for 1h 5m 9s, then reload.
      now = now.add(const Duration(hours: 1, minutes: 5, seconds: 9));
      final reloaded = await GameState.load(clock: () => now);
      expect(reloaded.phase, GamePhase.station);
      expect(
        reloaded.raceElapsed,
        const Duration(hours: 1, minutes: 5, seconds: 9),
      );
    });

    test('transition screen state is persisted', () async {
      final s = await GameState.load();
      await s.startGame(startStation: 4, groupWord: 'חנוכה', apiKey: 'k');
      await s.startRace();
      await s.completeCurrentStation();
      final reloaded = await GameState.load();
      expect(reloaded.phase, GamePhase.transition);
      expect(reloaded.currentStation, 4);
      expect(reloaded.nextStation, 1);
    });

    test(
      'guide pass only acts on a station or the run-to-guide screen',
      () async {
        final s = await GameState.load();
        await s.startGame(startStation: 4, groupWord: 'חנוכה', apiKey: 'k');
        await s.applyGuidePass(); // ready screen: no effect
        expect(s.phase, GamePhase.ready);
        await s.startRace();
        await s.applyGuidePass(); // station → transition
        expect(s.phase, GamePhase.transition);
        await s.applyGuidePass(); // transition: no effect
        expect(s.phase, GamePhase.transition);
        expect(s.currentStepIndex, 0);
      },
    );

    test('font scale is clamped and persisted', () async {
      final s = await GameState.load();
      await s.setFontScale(5);
      expect(s.fontScale, GameState.maxFontScale);
      expect((await GameState.load()).fontScale, GameState.maxFontScale);
    });

    test('admin requires the PIN and can jump/reset', () async {
      final s = await GameState.load();
      expect(() => s.adminJumpToStation(3), throwsStateError);
      expect(s.unlockAdmin('000000'), isFalse);
      expect(s.unlockAdmin('643216'), isTrue);

      await s.adminJumpToStation(5); // no team yet -> test team created
      expect(s.hasStarted, isTrue);
      expect(s.currentStation, 5);

      await s.adminJumpToStation(2);
      expect(s.currentStation, 2);

      await s.adminShowRunToGuide();
      expect(s.phase, GamePhase.runToGuide);
      await s.adminFinishGame();
      expect(s.phase, GamePhase.victory);
      await s.adminShowReady();
      expect(s.phase, GamePhase.ready);
      expect(s.raceElapsed, isNull);
      await s.adminFinishGame();

      await s.setFontScale(1.5);
      await s.adminResetGame();
      final prefs = await SharedPreferences.getInstance();
      for (final key in [
        'raceStartTimeMs',
        'raceEndTimeMs',
        'raceElapsedMs',
        'stationCompleted',
      ]) {
        expect(prefs.get(key), isNull, reason: key);
      }
      expect(s.hasStarted, isFalse);
      expect(s.fontScale, 1.5);
      final reloaded = await GameState.load();
      expect(reloaded.hasStarted, isFalse);
      expect(reloaded.adminMode, isFalse);
    });

    test('station 1 progress persists', () async {
      final s = await GameState.load();
      await s.setStation1Photo('a', '/tmp/a.jpg');
      await s.setStation1Status('a', 'passed');
      final r = await GameState.load();
      expect(r.station1Photos, {'a': '/tmp/a.jpg'});
      expect(r.station1Status, {'a': 'passed'});
    });
  });

  group('QrPayload', () {
    test('parses START', () {
      final p = QrPayload.parse('START|4|חנוכה|AIzaSy123');
      expect(p, isA<StartQr>());
      p as StartQr;
      expect(p.startStation, 4);
      expect(p.groupWord, 'חנוכה');
      expect(p.apiKey, 'AIzaSy123');
    });

    test('groupWord must be one of the five words', () {
      for (final w in GameState.groupWords) {
        expect(QrPayload.parse('START|1|$w|k'), isA<StartQr>(), reason: w);
      }
      expect(QrPayload.parse('START|1|סביבון|k'), isA<InvalidQr>());
      expect(QrPayload.parse('START|1|hello|k'), isA<InvalidQr>());
      // Niqqud is tolerated; the canonical spelling is stored.
      final p = QrPayload.parse('START|1|חֲנוּכָּה|k') as StartQr;
      expect(p.groupWord, 'חנוכה');
    });

    test('LETTER requires a single Hebrew letter', () {
      expect((QrPayload.parse('LETTER|ם') as LetterQr).letter, 'ם');
      expect((QrPayload.parse('LETTER|וּ') as LetterQr).letter, 'ו');
      expect(QrPayload.parse('LETTER|A'), isA<InvalidQr>());
      expect(QrPayload.parse('LETTER|5'), isA<InvalidQr>());
      expect(QrPayload.parse('LETTER|'), isA<InvalidQr>());
      expect(QrPayload.parse('LETTER|?'), isA<InvalidQr>());
    });

    test('rejects station 5 as a start', () {
      expect(QrPayload.parse('START|5|x|y'), isA<InvalidQr>());
    });

    test('parses GUIDE and LETTER', () {
      expect(QrPayload.parse('GUIDE|PASS'), isA<GuidePassQr>());
      final l = QrPayload.parse('LETTER|ו');
      expect(l, isA<LetterQr>());
      expect((l as LetterQr).letter, 'ו');
      expect(QrPayload.parse('LETTER|אב'), isA<InvalidQr>());
      expect(QrPayload.parse('hello'), isA<InvalidQr>());
    });
  });
}

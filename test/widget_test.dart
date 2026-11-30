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
    test('progresses through all steps to victory and persists', () async {
      final s = await GameState.load();
      expect(s.hasStarted, isFalse);
      await s.startGame(startStation: 7, groupWord: 'נס', apiKey: 'k');
      expect(s.currentStation, 7);
      for (var i = 0; i < 6; i++) {
        await s.completeCurrentStation();
      }
      expect(s.currentStepIndex, 6);
      expect(s.currentStation, 5);
      expect(s.isOnFinalStation, isTrue);
      await s.completeCurrentStation();
      expect(s.isFinished, isTrue);

      final reloaded = await GameState.load();
      expect(reloaded.startStation, 7);
      expect(reloaded.groupWord, 'נס');
      expect(reloaded.isFinished, isTrue);
    });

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

      await s.setFontScale(1.5);
      await s.adminResetGame();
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

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/services/station1_photo_store.dart';
import 'package:hanukkah_hunt/services/station1_photo_store_memory.dart';
import 'package:hanukkah_hunt/state/game_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tmp;
  late Station1PhotoStore store;
  final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 1, 2, 3]);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('station1_store_');
    store = Station1PhotoStore(baseDirectoryPath: () async => tmp.path);
  });
  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Directory storeDir() =>
      Directory('${tmp.path}/${Station1PhotoStore.folderName}');

  group('Station1PhotoStore', () {
    test('copies out of the cache, replaces and deletes the source', () async {
      final cache = File('${tmp.path}/picker_cache.jpg')
        ..writeAsBytesSync(bytes);
      final first = await store.save('ח', bytes, sourcePath: cache.path);
      expect(first, startsWith(storeDir().path));
      expect(File(first).readAsBytesSync(), bytes);
      expect(cache.existsSync(), isFalse, reason: 'cache copy removed');

      final second = await store.save('ח', bytes, replacing: first);
      expect(File(first).existsSync(), isFalse, reason: 'old photo replaced');
      expect(File(second).existsSync(), isTrue);
    });

    test('never deletes files outside the store', () async {
      final outside = File('${tmp.path}/keep.jpg')..writeAsBytesSync(bytes);
      await store.delete(outside.path);
      expect(outside.existsSync(), isTrue);
    });

    test('clearAll removes every stored photo', () async {
      await store.save('ח', bytes);
      await store.save('נ', bytes);
      await store.clearAll();
      expect(storeDir().existsSync(), isFalse);
    });
  });

  group('GameState Station 1 cleanup', () {
    Future<GameState> onStation1() async {
      final s = await GameState.load(photoStore: store);
      await s.startGame(startStation: 1, groupWord: 'חנוכה', apiKey: 'k');
      await s.startRace();
      final path = await store.save('ח', bytes);
      await s.setStation1Photo('ח', path);
      await s.setStation1Status('ח', 'passed');
      await s.setStation1Word('ח', 'חלון');
      return s;
    }

    test(
      'completing Station 1 persists completion first, then clears data',
      () async {
        final s = await onStation1();
        await s.completeCurrentStation();

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('stationCompleted'), isTrue);
        expect(s.phase, GamePhase.transition);
        expect(s.nextStation, 2);
        expect(prefs.getString('station1Photos'), isNull);
        expect(prefs.getString('station1Status'), isNull);
        expect(prefs.getString('station1Words'), isNull);
        expect(s.station1Photos, isEmpty);
        expect(storeDir().existsSync(), isFalse);
      },
    );

    test('completing another station keeps Station 1 files', () async {
      final s = await GameState.load(photoStore: store);
      await s.startGame(startStation: 4, groupWord: 'חנוכה', apiKey: 'k');
      await s.startRace();
      final path = await store.save('ח', bytes);
      await s.completeCurrentStation(); // leaves station 4
      expect(File(path).existsSync(), isTrue);
    });

    test('reset progress deletes the photo files', () async {
      final s = await onStation1();
      s.unlockAdmin(GameState.adminPin);
      await s.adminResetGame();
      expect(storeDir().existsSync(), isFalse);
      expect(s.station1Photos, isEmpty);
    });

    test('a new team (START) deletes the previous team photos', () async {
      final s = await onStation1();
      await s.startGame(startStation: 2, groupWord: 'מכבים', apiKey: 'k');
      expect(storeDir().existsSync(), isFalse);
    });
  });

  group('Web memory store', () {
    test('keeps bytes for the session; replace and clear work', () async {
      final mem = MemoryStation1PhotoStore();
      final a = await mem.save('ח', bytes);
      expect(a, startsWith('memory://'));
      expect(await mem.read(a), bytes);

      final b = await mem.save('ח', Uint8List.fromList([9]), replacing: a);
      expect(await mem.read(a), isNull, reason: 'old photo replaced');
      expect(await mem.read(b), [9]);

      await mem.clearAll();
      expect(await mem.read(b), isNull);
    });

    test(
      'a fresh store (e.g. after a page reload) has no old photos',
      () async {
        final key = await MemoryStation1PhotoStore().save('ח', bytes);
        expect(await MemoryStation1PhotoStore().read(key), isNull);
      },
    );
  });
}

import 'dart:typed_data';

import 'station1_photo_store_memory.dart'
    if (dart.library.io) 'station1_photo_store_io.dart'
    as impl;

/// Where Station 1 photos live while the team works on the station.
///
/// - Android / native: files in the app's documents directory
///   (`station1_photo_store_io.dart`), so the OS can't evict them mid-game
///   and they survive an app restart.
/// - Web: an in-memory map for the current browser session
///   (`station1_photo_store_memory.dart`). Photos are deliberately NOT put in
///   SharedPreferences / localStorage, whose ~5MB quota a few photos would
///   exhaust. Each letter's status and word are still persisted by
///   GameState, so after a page reload approved letters stay approved and
///   only un-approved photos need retaking.
///
/// The conditional import guarantees no `dart:io` code is compiled for Web.
abstract class Station1PhotoStore {
  /// [baseDirectoryPath] only matters on native platforms (used by tests).
  factory Station1PhotoStore({Future<String> Function()? baseDirectoryPath}) =>
      impl.createStation1PhotoStore(baseDirectoryPath: baseDirectoryPath);

  static const String folderName = 'station1_photos';

  /// Stores [bytes] for [slot] and returns a key (a file path on native)
  /// to persist. Deletes [replacing] (the slot's previous photo) and, on
  /// native, [sourcePath] (image_picker's cache copy) when given.
  Future<String> save(
    String slot,
    Uint8List bytes, {
    String? replacing,
    String? sourcePath,
  });

  /// The bytes for a key returned by [save], or null if they are gone
  /// (e.g. Web after a page reload).
  Future<Uint8List?> read(String key);

  /// Deletes one stored photo; keys not from this store are ignored.
  Future<void> delete(String? key);

  /// Removes every stored Station 1 photo.
  Future<void> clearAll();
}

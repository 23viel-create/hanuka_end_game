import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Keeps Station 1 photos in the app's documents directory.
///
/// image_picker writes to the cache directory, which Android may evict at
/// any time; a team can spend a long while on Station 1, so its photos are
/// copied here and deleted once Station 1 completes or the game resets.
///
/// File operations are synchronous on purpose: photos are ~100–300 KB after
/// image_picker compression, and sync IO keeps widget tests deterministic.
class Station1PhotoStore {
  Station1PhotoStore({Future<Directory> Function()? baseDirectory})
    : _baseDirectory = baseDirectory ?? getApplicationDocumentsDirectory;

  static const String folderName = 'station1_photos';

  final Future<Directory> Function() _baseDirectory;
  Directory? _dir;

  Future<Directory> _directory() async {
    final dir = _dir ??= Directory(
      '${(await _baseDirectory()).path}/$folderName',
    );
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  /// Writes [bytes] for [slot] and returns the persistent file path.
  /// Deletes [replacing] (the slot's previous photo) and [sourcePath] (the
  /// image_picker cache copy) when given.
  Future<String> save(
    String slot,
    Uint8List bytes, {
    String? replacing,
    String? sourcePath,
  }) async {
    final dir = await _directory();
    // Hebrew letters in file names are fine on Android, but code units keep
    // the names ASCII-safe for any tooling.
    final name =
        'slot_${slot.codeUnits.join('_')}_'
        '${DateTime.now().microsecondsSinceEpoch}.jpg';
    final file = File('${dir.path}/$name')
      ..writeAsBytesSync(bytes, flush: true);
    await delete(replacing);
    if (sourcePath != null && sourcePath != file.path) {
      _tryDelete(File(sourcePath));
    }
    return file.path;
  }

  /// Deletes a photo previously returned by [save]. Paths outside the store
  /// are ignored so this can never delete unrelated files.
  Future<void> delete(String? path) async {
    if (path == null) return;
    final dir = await _directory();
    if (!path.startsWith('${dir.path}/')) return;
    _tryDelete(File(path));
  }

  /// Removes every stored Station 1 photo.
  Future<void> clearAll() async {
    final dir = await _directory();
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Best effort: leftover files are harmless.
    }
  }

  static void _tryDelete(File file) {
    try {
      if (file.existsSync()) file.deleteSync();
    } on FileSystemException {
      // Best effort.
    }
  }
}

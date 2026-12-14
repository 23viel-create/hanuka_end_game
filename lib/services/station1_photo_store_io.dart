import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'station1_photo_store.dart';

/// Picked by the conditional import in station1_photo_store.dart wherever
/// `dart:io` exists.
Station1PhotoStore createStation1PhotoStore({
  Future<String> Function()? baseDirectoryPath,
}) => IoStation1PhotoStore(baseDirectoryPath: baseDirectoryPath);

/// Native (Android) store: keeps Station 1 photos in the app's documents
/// directory.
///
/// image_picker writes to the cache directory, which Android may evict at
/// any time; a team can spend a long while on Station 1, so its photos are
/// copied here and deleted once Station 1 completes or the game resets.
///
/// File operations are synchronous on purpose: photos are ~100–300 KB after
/// image_picker compression, and sync IO keeps widget tests deterministic.
class IoStation1PhotoStore implements Station1PhotoStore {
  IoStation1PhotoStore({Future<String> Function()? baseDirectoryPath})
    : _baseDirectoryPath =
          baseDirectoryPath ??
          (() async => (await getApplicationDocumentsDirectory()).path);

  final Future<String> Function() _baseDirectoryPath;
  Directory? _dir;

  Future<Directory> _directory() async {
    final dir = _dir ??= Directory(
      '${await _baseDirectoryPath()}/${Station1PhotoStore.folderName}',
    );
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  @override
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

  @override
  Future<Uint8List?> read(String path) async {
    final dir = await _directory();
    if (!path.startsWith('${dir.path}/')) return null;
    final file = File(path);
    try {
      return file.existsSync() ? file.readAsBytesSync() : null;
    } on FileSystemException {
      return null;
    }
  }

  /// Paths outside the store are ignored so this can never delete unrelated
  /// files.
  @override
  Future<void> delete(String? path) async {
    if (path == null) return;
    final dir = await _directory();
    if (!path.startsWith('${dir.path}/')) return;
    _tryDelete(File(path));
  }

  @override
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

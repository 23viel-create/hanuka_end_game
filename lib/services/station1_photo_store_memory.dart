import 'dart:typed_data';

import 'station1_photo_store.dart';

/// Picked by the conditional import in station1_photo_store.dart where
/// `dart:io` is unavailable (Web).
Station1PhotoStore createStation1PhotoStore({
  Future<String> Function()? baseDirectoryPath,
}) => MemoryStation1PhotoStore();

/// Web store: photo bytes for the current browser session only.
///
/// Raw images are intentionally not written to SharedPreferences /
/// localStorage (≈5MB quota). After a reload [read] returns null for old
/// keys and the Station 1 screen asks for a new photo for that letter.
class MemoryStation1PhotoStore implements Station1PhotoStore {
  static const String _prefix = 'memory://${Station1PhotoStore.folderName}/';

  final Map<String, Uint8List> _photos = {};
  int _counter = 0;

  @override
  Future<String> save(
    String slot,
    Uint8List bytes, {
    String? replacing,
    String? sourcePath,
  }) async {
    final key = '$_prefix${slot.codeUnits.join('_')}_${_counter++}';
    _photos[key] = bytes;
    await delete(replacing);
    return key;
  }

  @override
  Future<Uint8List?> read(String key) async => _photos[key];

  @override
  Future<void> delete(String? key) async {
    if (key != null) _photos.remove(key);
  }

  @override
  Future<void> clearAll() async => _photos.clear();
}

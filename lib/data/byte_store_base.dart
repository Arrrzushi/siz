import 'dart:typed_data';

/// Somewhere on this device to keep pictures.
abstract interface class ByteStore {
  Future<Uint8List?> read(String id);
  Future<void> write(String id, Uint8List bytes);
  Future<void> delete(String id);
}

class MemoryByteStore implements ByteStore {
  final _all = <String, Uint8List>{};
  @override
  Future<Uint8List?> read(String id) async => _all[id];
  @override
  Future<void> write(String id, Uint8List bytes) async => _all[id] = bytes;
  @override
  Future<void> delete(String id) async => _all.remove(id);
}

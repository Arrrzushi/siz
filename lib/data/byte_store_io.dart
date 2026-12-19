import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'byte_store_base.dart';

/// One file per picture, in the app's own folder. Only the id is remembered,
/// never the full path: iOS moves the folder whenever the app is updated.
class DeviceByteStore implements ByteStore {
  Future<File> _file(String id) async {
    final home = await getApplicationDocumentsDirectory();
    return File('${home.path}/photos/$id.jpg');
  }

  @override
  Future<Uint8List?> read(String id) async {
    final f = await _file(id);
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<void> write(String id, Uint8List bytes) async {
    final f = await _file(id);
    await f.parent.create(recursive: true);
    await f.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<void> delete(String id) async {
    final f = await _file(id);
    if (await f.exists()) await f.delete();
  }
}

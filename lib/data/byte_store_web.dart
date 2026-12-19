import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'byte_store_base.dart';

/// Pictures in the browser's own database. Local storage is too small.
class DeviceByteStore implements ByteStore {
  static const _name = 'siz.photos';
  web.IDBDatabase? _db;

  Future<JSAny?> _wait(web.IDBRequest request) {
    final done = Completer<JSAny?>();
    request.onsuccess = ((web.Event _) => done.complete(request.result)).toJS;
    request.onerror = ((web.Event _) {
      done.completeError(StateError(request.error?.message ?? 'The browser refused.'));
    }).toJS;
    return done.future;
  }

  Future<web.IDBObjectStore> _open(String mode) async {
    var db = _db;
    if (db == null) {
      final request = web.window.indexedDB.open(_name, 1);
      request.onupgradeneeded = ((web.Event _) {
        (request.result! as web.IDBDatabase).createObjectStore(_name);
      }).toJS;
      db = _db = (await _wait(request))! as web.IDBDatabase;
    }
    return db.transaction(_name.toJS, mode).objectStore(_name);
  }

  @override
  Future<Uint8List?> read(String id) async {
    final found = await _wait((await _open('readonly')).get(id.toJS));
    return found == null ? null : (found as JSUint8Array).toDart;
  }

  @override
  Future<void> write(String id, Uint8List bytes) async {
    await _wait((await _open('readwrite')).put(bytes.toJS, id.toJS));
  }

  @override
  Future<void> delete(String id) async {
    await _wait((await _open('readwrite')).delete(id.toJS));
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'byte_store_base.dart';

/// A picture on this device: a print on the door, or the receipt behind a
/// bill.
class Photo {
  const Photo({
    required this.id,
    required this.flat,
    required this.width,
    required this.height,
    this.bill,
    this.caption = '',
    this.drawn = false,
  });
  final String id;
  final String flat;
  final int width;
  final int height;

  /// Set when it is the receipt for a bill, not a print on the door.
  final String? bill;
  final String caption;

  /// Painted by the app for the sample flat. There is no file behind it.
  final bool drawn;

  Photo withCaption(String text) => Photo(
    id: id,
    flat: flat,
    width: width,
    height: height,
    bill: bill,
    caption: text,
    drawn: drawn,
  );

  Json toJson() => {
    'id': id,
    'flat': flat,
    'width': width,
    'height': height,
    'bill': bill,
    'caption': caption,
    'drawn': drawn,
  };

  factory Photo.fromJson(Json j) => Photo(
    id: j['id'] as String,
    flat: j['flat'] as String,
    width: (j['width'] as num).toInt(),
    height: (j['height'] as num).toInt(),
    bill: j['bill'] as String?,
    caption: j['caption'] as String? ?? '',
    drawn: j['drawn'] as bool? ?? false,
  );
}

/// What belongs to this phone and not to the flat: photos, where they hang,
/// and whether the app makes a sound. It never goes to a server, even when
/// the flat itself is shared.
class DeviceBox extends ChangeNotifier {
  DeviceBox(this._bytes);
  static const _key = 'siz.device';

  final ByteStore _bytes;
  final Map<String, Photo> _photos = {};
  final Map<String, Spot> _spots = {};
  final Map<String, String> _months = {};
  bool _quiet = false;

  Future<void> open() async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_key);
    if (text == null) return;
    try {
      final j = jsonDecode(text) as Json;
      _quiet = j['quiet'] as bool? ?? false;
      _months.addAll(Map<String, String>.from(j['months'] as Map? ?? const {}));
      for (final p in j['photos'] as List? ?? const []) {
        final photo = Photo.fromJson(Json.from(p as Map));
        _photos[photo.id] = photo;
      }
      for (final s in j['spots'] as List? ?? const []) {
        final spot = Spot.fromJson(Json.from(s as Map));
        _spots[spot.id] = spot;
      }
    } catch (_) {
      // Losing where the photos hung is not worth stopping the app for.
    }
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'quiet': _quiet,
        'months': _months,
        'photos': [for (final p in _photos.values) p.toJson()],
        'spots': [for (final s in _spots.values) s.toJson()],
      }),
    );
  }

  bool get quiet => _quiet;
  set quiet(bool v) {
    if (v == _quiet) return;
    _quiet = v;
    unawaited(_save());
  }

  /// The last month-end receipt that was opened, as `2026-11`.
  String? readMonth(String flat) => _months[flat];
  void markMonth(String flat, String month) {
    if (_months[flat] == month) return;
    _months[flat] = month;
    unawaited(_save());
  }

  Map<String, Spot> get spots => _spots;

  List<Photo> prints(String flat) => [
    for (final p in _photos.values)
      if (p.flat == flat && p.bill == null) p,
  ];

  Photo? receiptFor(String bill) =>
      _photos.values.where((p) => p.bill == bill).firstOrNull;

  Future<Uint8List?> read(String id) => _bytes.read(id);

  Future<void> add(Photo photo, Uint8List? bytes, {Spot? spot}) async {
    if (bytes != null) await _bytes.write(photo.id, bytes);
    _photos[photo.id] = photo;
    if (spot != null) _spots[spot.id] = spot;
    await _save();
  }

  Future<void> caption(String id, String text) async {
    final p = _photos[id];
    if (p == null) return;
    _photos[id] = p.withCaption(text);
    await _save();
  }

  /// Takes it down. Returns a way to put it back up.
  Future<Future<void> Function()> remove(String id) async {
    final photo = _photos.remove(id);
    final spot = _spots.remove('photo_$id');
    final bytes = photo == null || photo.drawn ? null : await _bytes.read(id);
    await _bytes.delete(id);
    await _save();
    return () async {
      if (photo != null) await add(photo, bytes, spot: spot);
    };
  }

  Future<void> place(Iterable<Spot> spots) async {
    for (final s in spots) {
      _spots[s.id] = s;
    }
    await _save();
  }

  Future<void> tidy(String flat) async {
    for (final p in prints(flat)) {
      _spots.remove('photo_${p.id}');
    }
    await _save();
  }

  /// Everything that belonged to one flat.
  Future<void> forget(String flat) async {
    final gone = [for (final p in _photos.values) if (p.flat == flat) p];
    _months.remove(flat);
    for (final p in gone) {
      _photos.remove(p.id);
      _spots.remove('photo_${p.id}');
      if (!p.drawn) await _bytes.delete(p.id);
    }
    await _save();
  }
}

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../data/device_box.dart';
import 'art/postcard.dart';

/// Turns stored pictures into something the door can paint. Pictures are
/// developed once, when first asked for, and everyone listening repaints.
class Darkroom extends ChangeNotifier {
  Darkroom._(this._box);
  static final _rooms = Expando<Darkroom>();

  static Darkroom of(DeviceBox box) => _rooms[box] ??= Darkroom._(box);

  final DeviceBox _box;
  final Map<String, ui.Image> _done = {};
  final Set<String> _busy = {};

  /// Null while it is still developing, or if the file has gone.
  ui.Image? operator [](Photo p) {
    final image = _done[p.id];
    if (image == null && _busy.add(p.id)) unawaited(_develop(p));
    return image;
  }

  Future<void> _develop(Photo p) async {
    // Never in the middle of somebody else's layout.
    await Future<void>.delayed(Duration.zero);
    try {
      if (p.drawn) {
        _done[p.id] = drawPostcard(p.width, p.height);
      } else {
        final bytes = await _box.read(p.id);
        if (bytes == null) return;
        _done[p.id] = await decode(bytes, width: p.width > 900 ? 900 : null);
      }
    } catch (_) {
      // An unreadable file stays a blank print with its caption.
      return;
    }
    notifyListeners();
  }

  static Future<ui.Image> decode(Uint8List bytes, {int? width}) async {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: width);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }
}

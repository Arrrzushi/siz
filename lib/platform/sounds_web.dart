import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

/// Web Audio, so quick sounds can overlap and start on time.
class SoundPlayer {
  web.AudioContext? _out;
  final Map<String, web.AudioBuffer> _ready = {};
  final Set<String> _asked = {};

  void play(String name, double level) {
    try {
      final out = _out ??= web.AudioContext();
      if (out.state == 'suspended') unawaited(out.resume().toDart);
      final buffer = _ready[name];
      if (buffer == null) {
        if (_asked.add(name)) unawaited(_load(out, name, level));
        return;
      }
      final source = out.createBufferSource()..buffer = buffer;
      final gain = out.createGain()..gain.value = level;
      source.connect(gain);
      gain.connect(out.destination);
      source.start();
    } catch (_) {
      // No sound card, or a browser that says no. The app works without.
    }
  }

  Future<void> _load(web.AudioContext out, String name, double level) async {
    try {
      final file = await rootBundle.load('assets/sounds/$name.wav');
      final bytes = file.buffer.asUint8List(file.offsetInBytes, file.lengthInBytes);
      _ready[name] = await out
          .decodeAudioData(Uint8List.fromList(bytes).buffer.toJS)
          .toDart;
      play(name, level);
    } catch (_) {}
  }
}

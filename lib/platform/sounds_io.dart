import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

/// A small pool for each sound, so a fast run of them can overlap.
class SoundPlayer {
  final Map<String, Future<AudioPool>> _pools = {};
  Future<void>? _ready;

  void play(String name, double level) => unawaited(_play(name, level));

  Future<void> _play(String name, double level) async {
    try {
      // Play over music without stopping it, and obey the silent switch.
      await (_ready ??= AudioPlayer.global.setAudioContext(
        AudioContextConfig(
          focus: AudioContextConfigFocus.mixWithOthers,
          respectSilence: true,
        ).build(),
      ));
      final pool = await (_pools[name] ??= AudioPool.create(
        source: AssetSource('sounds/$name.wav'),
        maxPlayers: name == 'hole' || name == 'line' ? 4 : 2,
        playerMode: PlayerMode.lowLatency,
      ));
      await pool.start(volume: level);
    } catch (_) {
      // A phone that will not play it loses nothing it needs.
    }
  }
}

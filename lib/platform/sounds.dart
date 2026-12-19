import 'haptics.dart';
import 'sounds_io.dart' if (dart.library.js_interop) 'sounds_web.dart';

enum Sound { clack, hole, rip, pop, shut, line, cut, paper, stamp }

/// Short sounds for the things on the door. They are extra: everything they
/// say can be seen as well, and one switch turns them all off.
abstract final class Sounds {
  static bool quiet = false;
  static final _player = SoundPlayer();

  /// [level] is 0 to 1.
  static void play(Sound s, {double level = 1}) {
    if (quiet || !Haptics.touched || level <= .02) return;
    _player.play(s.name, level.clamp(0, 1).toDouble());
  }
}

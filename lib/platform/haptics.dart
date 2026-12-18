import 'dart:async';

import 'package:flutter/services.dart';

/// Small knocks for magnets and paper.
///
/// Nothing is felt before the first touch: the phone would buzz on its own
/// while the door fills up, and browsers refuse it anyway.
abstract final class Haptics {
  static bool touched = false;

  static void tick() => _play(HapticFeedback.selectionClick);
  static void light() => _play(HapticFeedback.lightImpact);
  static void medium() => _play(HapticFeedback.mediumImpact);

  static void _play(Future<void> Function() play) {
    if (touched) unawaited(play());
  }
}

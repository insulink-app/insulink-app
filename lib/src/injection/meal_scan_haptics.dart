import 'package:flutter/animation.dart';
import 'package:flutter/services.dart';

/// Ticks the phone along with the analysis' scan line ([position], 0 at the
/// top, 1 at the bottom): a light click each time the line passes one of
/// [notches] marks, so the clicks bunch where the line runs fast and thin out
/// where it slows, and a firmer bump as it turns. A stopped line, as with
/// reduced motion, stays silent.
class MealScanHaptics {
  MealScanHaptics(this.position);

  static const int notches = 6;

  final Animation<double> position;
  int _notch = 0;

  void start() {
    position.addListener(_tick);
  }

  void stop() {
    position.removeListener(_tick);
  }

  void _tick() {
    final notch = (position.value * notches).round();
    if (notch == _notch) {
      return;
    }
    _notch = notch;
    final turning = notch == 0 || notch == notches;
    final feedback = turning
        ? HapticFeedback.mediumImpact()
        : HapticFeedback.selectionClick();
    feedback.ignore();
  }
}

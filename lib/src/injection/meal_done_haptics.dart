import 'package:flutter/services.dart';

/// Buzzes the phone when a meal photo's analysis is done: three firm bumps,
/// unlike the light ticks that ran along the scan line ([MealScanHaptics]), so
/// a hand that stopped watching the screen still notices the answer.
///
/// ponytail: system haptics only, which stay faint with the phone lying on a
/// table and follow the system's touch feedback setting. A real vibration
/// pattern needs the VIBRATE permission and a vibrator plugin; add them when
/// this proves too weak.
class MealDoneHaptics {
  const MealDoneHaptics();

  static const int bumps = 3;
  static const Duration gap = Duration(milliseconds: 140);

  Future<void> play() async {
    for (var bump = 0; bump < bumps; bump++) {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(gap);
    }
  }
}

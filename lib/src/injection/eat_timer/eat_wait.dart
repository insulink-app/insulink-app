import 'dart:math';

import '../../pump/loop/loop_glucose.dart';
import '../pre_bolus/pre_bolus_planner.dart';

/// How long to wait between a bolus and the first bite (`docs/EAT_TIMER.md`).
///
/// Every doubt ends in no wait: eating at once is what happens without this
/// feature, while a wait too long is a low with insulin on board.
class EatWait {
  const EatWait({required this.lowMgdl, required this.longest});

  final int lowMgdl;

  /// The user's choice ([EatTimerSettings.longestWait]).
  final Duration longest;

  /// A smaller meal is a snack or treats a low. Neither waits.
  static const double minCarbs = 20;

  /// From here on the insulin tends to act before the carbs do, so a head
  /// start for it only deepens the dip.
  static const double largeCarbs = 90;
  static const double fattyGrams = 30;

  /// How far above the floor the full wait is reached.
  static const int fullWaitMgdl = 40;

  /// A shorter wait is not worth asking for.
  static const int shortestMinutes = 5;

  /// Below this nobody should wait, the same margin as for a pre-bolus.
  int get floorMgdl => lowMgdl + PreBolusPlanner.lowMarginMgdl;

  bool mustEatNow(LoopGlucose glucose) =>
      !glucose.isUsable ||
      glucose.mgdl < floorMgdl ||
      glucose.trendPerMinute < PreBolusPlanner.maxFallPerMinute;

  /// Grows with the distance from [floorMgdl] up to [longest], and never lasts
  /// past the moment the trend alone would reach that floor.
  Duration forMeal(
    LoopGlucose glucose, {
    required double carbs,
    required double fat,
  }) {
    if (mustEatNow(glucose) || carbs >= largeCarbs || fat >= fattyGrams) {
      return Duration.zero;
    }
    final room = glucose.mgdl - floorMgdl;
    final wanted = longest.inMinutes * min(1, room / fullWaitMgdl);
    final fall = -glucose.trendPerMinute;
    final minutes = (fall > 0 ? min(wanted, room / fall) : wanted).floor();
    return minutes < shortestMinutes
        ? Duration.zero
        : Duration(minutes: minutes);
  }
}

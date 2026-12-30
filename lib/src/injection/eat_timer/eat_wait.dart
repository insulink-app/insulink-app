import 'dart:math';

import '../../pump/loop/loop_glucose.dart';
import '../pre_bolus/pre_bolus_planner.dart';
import '../slow_meal.dart';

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

  /// Why [forMeal] gives this meal no wait, as the event log names it
  /// (`eat_wait_skipped`), or null when it gives one.
  String? skipReason(
    LoopGlucose glucose, {
    required double carbs,
    required double fat,
  }) {
    if (!glucose.isUsable) {
      return 'no_reading';
    }
    if (glucose.mgdl < floorMgdl) {
      return 'below_floor';
    }
    if (glucose.trendPerMinute < PreBolusPlanner.maxFallPerMinute) {
      return 'falling';
    }
    if (SlowMeal(carbs: carbs, fat: fat).isSlow) {
      return 'slow_meal';
    }
    final wait = forMeal(glucose, carbs: carbs, fat: fat);
    return wait == Duration.zero ? 'too_short' : null;
  }

  /// Grows with the distance from [floorMgdl] up to [longest], and never lasts
  /// past the moment the trend alone would reach that floor. A [SlowMeal] has
  /// none: a head start for its insulin only deepens the dip.
  Duration forMeal(
    LoopGlucose glucose, {
    required double carbs,
    required double fat,
  }) {
    if (mustEatNow(glucose) || SlowMeal(carbs: carbs, fat: fat).isSlow) {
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

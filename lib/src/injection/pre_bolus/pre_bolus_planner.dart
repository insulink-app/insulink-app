import 'dart:math';

import '../../profile/bolus/profile_bolus_state.dart';
import '../../pump/loop/loop_glucose.dart';
import '../../pump/protocol/pod_bolus_command.dart';
import '../../place/geo_place.dart';
import 'meal_routine.dart';

/// The pre-bolus the offer names, sized from the routine and the moment.
class PreBolusOffer {
  const PreBolusOffer({
    required this.routine,
    required this.units,
    required this.glucose,
  });

  final MealRoutine routine;

  /// On the pod's pulse grid, so the button delivers the number it shows.
  final double units;

  /// The reading it was sized for.
  final LoopGlucose glucose;
}

/// Decides whether a pre-bolus is due and how big it is (`docs/PRE_BOLUS.md`).
///
/// Every limit here keeps the offer away from a low: no offer below
/// [lowMarginMgdl] above the user's low line or while glucose falls faster
/// than [maxFallPerMinute], and the dose goes through the calculator's own
/// formula, so a reading under target and insulin already on board shrink it.
class PreBolusPlanner {
  const PreBolusPlanner({
    required this.bolus,
    required this.targetMgdl,
    required this.lowMgdl,
    required this.lead,
    required this.sharePercent,
  });

  final ProfileBolusState bolus;
  final int targetMgdl;
  final int lowMgdl;

  /// The user's choices ([PreBolusSettings]).
  final Duration lead;
  final int sharePercent;

  static const int lowMarginMgdl = 25;
  static const double maxFallPerMinute = -1.0;

  /// A dose below this is not worth a notification.
  static const double minUnits = 0.3;

  /// How long after it opened the offer may still go up, so a late tick or a
  /// late fix does not lose the day. Never past the usual start of the meal.
  static const Duration offerWindow = Duration(minutes: 10);

  /// Routines whose offer time is now.
  Iterable<MealRoutine> timely(List<MealRoutine> routines, DateTime now) =>
      routines.where((routine) {
        final open = now.difference(routine.offerOn(now, lead));
        return !open.isNegative && open < _windowOf(routine);
      });

  /// A routine that follows the wake-up may still be offered until its usual
  /// start: the wake-up is known only some minutes after it happened.
  Duration _windowOf(MealRoutine routine) =>
      routine.followsWakeUp || lead < offerWindow ? lead : offerWindow;

  /// The timely routine of the place the user is at, if any.
  MealRoutine? dueAt(Iterable<MealRoutine> timely, GeoPlace? here) {
    if (here == null) {
      return null;
    }
    return timely.where((routine) => here.isNear(routine.place)).firstOrNull;
  }

  bool glucoseAllows(LoopGlucose glucose) =>
      glucose.isUsable &&
      glucose.mgdl >= lowMgdl + lowMarginMgdl &&
      glucose.trendPerMinute >= maxFallPerMinute;

  /// The offer, never above the user's maximum bolus, or null when the dose
  /// comes out below [minUnits].
  PreBolusOffer? offer(
    MealRoutine routine,
    LoopGlucose glucose, {
    required double iobUnits,
    required double cobGrams,
    required DateTime now,
  }) {
    final units = PodBolusAmount.snapToPulse(
      min(
        bolus.maxBolus.toDouble(),
        bolus.suggestedBolus(
          carbs: routine.carbs * sharePercent / 100,
          glucoseMgdl: glucose.mgdl,
          targetMgdl: targetMgdl,
          iobUnits: iobUnits,
          cobGrams: cobGrams,
          at: now,
        ),
      ),
    );
    if (units < minUnits) {
      return null;
    }
    return PreBolusOffer(routine: routine, units: units, glucose: glucose);
  }
}

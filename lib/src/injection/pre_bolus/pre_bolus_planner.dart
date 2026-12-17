import '../../nutrition/meal/meal.dart';
import '../../profile/bolus/profile_bolus_state.dart';
import '../../pump/loop/loop_glucose.dart';
import '../../pump/protocol/pod_bolus_command.dart';
import 'meal_place.dart';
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
  });

  final ProfileBolusState bolus;
  final int targetMgdl;
  final int lowMgdl;

  /// Share of the routine's usual carbs the pre-bolus covers. The rest comes
  /// with the meal, sized for what is actually on the plate.
  static const double share = 0.5;

  static const int lowMarginMgdl = 25;
  static const double maxFallPerMinute = -1.0;

  /// A dose below this is not worth a notification.
  static const double minUnits = 0.3;

  /// A meal this recent means the user is eating already.
  static const Duration recentMeal = Duration(minutes: 60);

  /// How long after [MealRoutineFinder.lead] the offer may still go up, so a
  /// tick that came late or a fix that came late does not lose the day.
  static const Duration offerWindow = Duration(minutes: 10);

  /// Routines whose offer time is now, on this kind of day.
  Iterable<MealRoutine> timely(List<MealRoutine> routines, DateTime now) {
    final weekend = now.weekday >= DateTime.saturday;
    final minute = now.hour * 60 + now.minute;
    return routines.where((routine) {
      final opens = routine.minuteOfDay - MealRoutineFinder.lead.inMinutes;
      final offset = minute - opens;
      return routine.weekend == weekend &&
          offset >= 0 &&
          offset < offerWindow.inMinutes;
    });
  }

  /// The timely routine of the place the user is at, if any.
  MealRoutine? dueAt(Iterable<MealRoutine> timely, MealPlace? here) {
    if (here == null) {
      return null;
    }
    return timely.where((routine) => here.isNear(routine.place)).firstOrNull;
  }

  bool ateRecently(List<Meal> meals, DateTime now) => meals.any(
    (meal) =>
        meal.carbs >= MealRoutineFinder.minCarbs / 2 &&
        now.difference(meal.time) < recentMeal,
  );

  bool glucoseAllows(LoopGlucose glucose) =>
      glucose.isUsable &&
      glucose.mgdl >= lowMgdl + lowMarginMgdl &&
      glucose.trendPerMinute >= maxFallPerMinute;

  /// The offer, or null when the dose comes out below [minUnits].
  PreBolusOffer? offer(
    MealRoutine routine,
    LoopGlucose glucose, {
    required double iobUnits,
    required double cobGrams,
    required DateTime now,
  }) {
    final units = PodBolusAmount.snapToPulse(
      bolus.suggestedBolus(
        carbs: routine.carbs * share,
        glucoseMgdl: glucose.mgdl,
        targetMgdl: targetMgdl,
        iobUnits: iobUnits,
        cobGrams: cobGrams,
        at: now,
      ),
    );
    if (units < minUnits) {
      return null;
    }
    return PreBolusOffer(routine: routine, units: units, glucose: glucose);
  }
}

import 'dart:math';

import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';

/// What being under target already took off the boluses of this sitting, in
/// units.
///
/// A meal logged at 86 with a target of 127 gets less insulin: the calculator
/// takes the missing 41 mg/dL off the dose. Logged as two entries a few
/// minutes apart, the second lost the same 41 mg/dL again, and a dinner of
/// 121 g got half a unit less than it would have in one entry. The glucose is
/// under target once, so it is charged once.
///
/// Read off the meal log: a bolus smaller than its carbs called for, at a
/// glucose under target, was reduced, by at most what the glucose was short.
///
/// ponytail: a bolus the user lowered by hand reads as reduced too, up to the
/// same ceiling. That can only cancel the reduction of the next entry, never
/// add insulin on top of its carbs.
class SittingLowCharge {
  const SittingLowCharge(this._bolus, {required this.targetMgdl});

  final ProfileBolusState _bolus;
  final int targetMgdl;

  /// Entries this close together are one meal.
  static const Duration sitting = Duration(minutes: 30);

  double units(List<Meal> meals, DateTime now) => meals
      .where((meal) => _isThisSitting(meal, now))
      .fold(0, (sum, meal) => sum + _charged(meal));

  bool _isThisSitting(Meal meal, DateTime now) =>
      !meal.time.isAfter(now) && now.difference(meal.time) <= sitting;

  double _charged(Meal meal) {
    if (meal.glucoseMgdl <= 0 || meal.carbs <= 0) {
      return 0;
    }
    final short =
        (targetMgdl - meal.glucoseMgdl) / _bolus.correctionFactorAt(meal.time);
    final missing = meal.carbs / _bolus.carbFactorAt(meal.time) - meal.bolus;
    return max(0, min(short, missing));
  }
}

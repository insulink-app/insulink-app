import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/sitting_low_charge.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/profile/bolus/factor_schedule.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';

/// A glucose under target is taken off the dose once per sitting, replayed on
/// the dinner of 2026-12-18: 102 g and 19 g two minutes apart at 86, target
/// 127.5 (128 here), carb factor 21, correction factor 80.
void main() {
  final state = ProfileBolusState(
    correctionSchedule: FactorSchedule.flat(80),
    carbSchedule: FactorSchedule.flat(21),
    maxBolus: ProfileBolusState.defMaxBolus,
    insulinDurationH: ProfileBolusState.defInsulinDuration,
  );
  final charge = SittingLowCharge(state, targetMgdl: 128);
  final first = DateTime(2026, 12, 18, 20, 14);
  final second = DateTime(2026, 12, 18, 20, 16);

  Meal meal(DateTime time, double carbs, double bolus, {int glucose = 86}) =>
      Meal(
        time: time,
        carbs: carbs,
        glucoseMgdl: glucose,
        bolus: bolus,
        entries: const [],
      );

  double dose(double carbs, {double charged = 0}) => state.suggestedBolus(
    carbs: carbs,
    glucoseMgdl: 86,
    targetMgdl: 128,
    iobUnits: 5,
    cobGrams: 102,
    lowChargedUnits: charged,
    at: second,
  );

  test('the second entry of a sitting is not reduced again', () {
    final charged = charge.units([meal(first, 102, 4.3)], second);

    expect(charged, closeTo(0.525, 1e-9));
    expect(dose(19), closeTo(19 / 21 - 0.525, 1e-9));
    expect(dose(19, charged: charged), closeTo(19 / 21, 1e-9));
  });

  test('what was charged never adds insulin on top of the carbs', () {
    expect(dose(19, charged: 3), closeTo(19 / 21, 1e-9));
  });

  test('only a reduced meal bolus of the last half hour counts', () {
    final later = first.add(const Duration(minutes: 31));

    expect(charge.units([meal(first, 102, 4.3)], later), 0);
    expect(charge.units([meal(first, 102, 102 / 21)], second), 0);
    expect(charge.units([meal(first, 102, 4.3, glucose: 140)], second), 0);
    expect(charge.units([meal(first, 0, 0)], second), 0);
    expect(charge.units([meal(first, 102, 1)], second), closeTo(0.525, 1e-9));
  });
}

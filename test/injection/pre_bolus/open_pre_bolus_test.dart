import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/open_pre_bolus.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/profile/bolus/factor_schedule.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';

/// The pre-bolus must be taken off its meal exactly once. Counted twice the
/// meal is underdosed; not counted, the meal gets those units a second time.
void main() {
  const duration = Duration(hours: 4);
  final givenAt = DateTime(2026, 12, 17, 11, 25);

  final preBolus = Meal(
    time: givenAt,
    carbs: 0,
    glucoseMgdl: 120,
    bolus: 2,
    entries: const [],
    deliveredByPump: true,
  );
  final record = OpenPreBolus(mealKey: preBolus.logKey, units: 2, at: givenAt);

  Meal eaten(int minutesLater, double carbs) => Meal(
    time: givenAt.add(Duration(minutes: minutesLater)),
    carbs: carbs,
    glucoseMgdl: 110,
    bolus: 0,
    entries: const [],
  );

  test('waits for its meal until linked to one', () {
    final lunch = eaten(20, 80);
    final linked = PreBolusCredit(preBolus, duration).linkedTo(lunch)!;

    expect(record.waitingEntry([preBolus], now: lunch.time), preBolus);
    expect(linked.splitOf, lunch.logKey);
    expect(record.waitingEntry([linked, lunch], now: lunch.time), isNull);
  });

  test('rescue carbs in between do not use it up', () {
    final rescue = eaten(15, 15);

    expect(record.waitingEntry([preBolus, rescue], now: rescue.time), preBolus);
  });

  test('lapses after its lifetime', () {
    final late = givenAt.add(
      OpenPreBolus.lifetime + const Duration(minutes: 1),
    );

    expect(record.waitingEntry([preBolus], now: late), isNull);
  });

  test('warns once when nothing was eaten after half an hour', () {
    final early = givenAt.add(const Duration(minutes: 29));
    final due = givenAt.add(OpenPreBolus.unmatchedAfter);

    expect(record.needsWarning([preBolus], early), isFalse);
    expect(record.needsWarning([preBolus], due), isTrue);
    expect(record.markWarned().needsWarning([preBolus], due), isFalse);
    expect(record.needsWarning([preBolus, eaten(25, 40)], due), isFalse);
  });

  test('right after the pre-bolus nearly all of it is still credit', () {
    final credit = PreBolusCredit(preBolus, duration);

    expect(credit.activeUnits(now: givenAt), closeTo(2, 0.01));
    expect(
      credit.activeUnits(now: givenAt.add(const Duration(minutes: 20))),
      lessThan(2),
    );
    expect(const PreBolusCredit(null, duration).activeUnits(), 0);
  });

  test('round trips through storage', () {
    final parsed = OpenPreBolus.parse(record.markWarned().encode())!;

    expect(parsed.mealKey, record.mealKey);
    expect(parsed.units, 2);
    expect(parsed.at, givenAt);
    expect(parsed.warned, isTrue);
    expect(OpenPreBolus.parse('not json'), isNull);
  });

  /// 80 g at a carb factor of 10 is 8 U, 150 mg/dL against 110 at a correction
  /// factor of 40 is 1 U more: 9 U in all, 2 of them already given ahead.
  test('the calculator gives the meal what the pre-bolus did not', () {
    final bolus = ProfileBolusState(
      correctionSchedule: FactorSchedule.flat(40),
      carbSchedule: FactorSchedule.flat(10),
      maxBolus: 10,
      insulinDurationH: 4,
    );
    double calculator(double iobUnits) => bolus.suggestedBolus(
      carbs: 80,
      glucoseMgdl: 150,
      targetMgdl: 110,
      iobUnits: iobUnits,
      at: givenAt,
    );

    final credited = PreBolusCredit(
      preBolus,
      duration,
    ).suggestion(calculator, 2, now: givenAt);

    expect(credited, closeTo(7, 0.01));
    expect(calculator(2), 8, reason: 'without the credit: 10 U in all');
  });
}

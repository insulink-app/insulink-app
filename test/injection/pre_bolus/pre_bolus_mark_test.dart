import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/open_pre_bolus.dart';
import 'package:insulink/src/injection/pre_bolus/pre_bolus_mark.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';

/// A bolus marked as a pre-bolus by hand has to end up exactly where the
/// offer's dose does: one open record the next meal takes it off by.
void main() {
  final givenAt = DateTime(2026, 3, 4, 7, 10);

  Meal logged(int minutesLater, {double carbs = 0, double bolus = 0}) => Meal(
    time: givenAt.add(Duration(minutes: minutesLater)),
    carbs: carbs,
    glucoseMgdl: 130,
    bolus: bolus,
    entries: const [],
  );

  PreBolusMark mark({
    double carbs = 0,
    double units = 1.5,
    bool split = false,
    OpenPreBolus? open,
    List<Meal> meals = const [],
  }) => PreBolusMark(
    carbs: carbs,
    units: units,
    split: split,
    open: open,
    meals: meals,
  );

  test('only a dose given at once can be one, with carbs or without', () {
    expect(mark().allowed, isTrue);
    expect(mark(carbs: 30).allowed, isTrue);
    expect(mark(carbs: 30).forMeal, isTrue);
    expect(mark(units: 0).allowed, isFalse);
    expect(mark(split: true).allowed, isFalse);
  });

  /// [PreBolusMark.allowed] asks the clock, so this one is set before now.
  test('not while another pre-bolus still waits', () {
    final earlier = Meal(
      time: DateTime.now().subtract(const Duration(minutes: 20)),
      carbs: 0,
      glucoseMgdl: 130,
      bolus: 1,
      entries: const [],
    );
    final open = OpenPreBolus(
      mealKey: earlier.logKey,
      units: 1,
      at: earlier.time,
    );
    final lapsed = OpenPreBolus(
      mealKey: earlier.logKey,
      units: 1,
      at: earlier.time.subtract(OpenPreBolus.lifetime),
    );

    expect(mark(open: open, meals: [earlier]).allowed, isFalse);
    expect(mark(open: lapsed, meals: [earlier]).allowed, isTrue);
  });

  test('the record waits for the next meal like the offer\'s does', () {
    final entry = logged(0, bolus: 1.5);
    final record = mark().record(entry);
    final breakfast = logged(25, carbs: 50);
    final credit = PreBolusCredit(
      record.waitingEntry([entry], now: breakfast.time),
      const Duration(hours: 4),
    );
    final linked = credit.linkedTo(breakfast)!;

    expect(record.units, 1.5);
    expect(credit.activeUnits(now: breakfast.time), greaterThan(1));
    expect(record.waitingEntry([linked, breakfast]), isNull);
    expect(record.needsWarning([entry], logged(30).time), isTrue);
  });
}

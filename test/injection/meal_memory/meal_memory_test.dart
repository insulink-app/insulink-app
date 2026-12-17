import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/meal_memory/meal_memory.dart';
import 'package:insulink/src/injection/meal_memory/meal_reaction.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';

void main() {
  final now = DateTime(2026, 12, 17, 18);
  final yesterday = DateTime(2026, 12, 16, 18);

  Meal meal(
    DateTime time,
    Map<String, double> foods, {
    double typed = 0,
    double bolus = 5,
    int? splitOf,
  }) => Meal(
    time: time,
    carbs: foods.values.fold(typed, (sum, carbs) => sum + carbs),
    glucoseMgdl: 120,
    bolus: bolus,
    splitOf: splitOf,
    entries: [
      for (final food in foods.entries)
        MealEntry(
          name: food.key,
          unit: 'g',
          amount: 100,
          carbs: food.value,
          protein: 0,
        ),
    ],
  );

  /// 120 at first, 200 after an hour, 90 after two and 110 from then on.
  int curve(int minute) => switch (minute) {
    < 60 => 120,
    < 120 => 200,
    < 150 => 90,
    _ => 110,
  };

  Map<int, int> readings(DateTime from, DateTime to) {
    final first = from.millisecondsSinceEpoch ~/ 60000;
    final length = to.difference(from).inMinutes;
    return {
      for (var minute = 0; minute <= length; minute += 5)
        first + minute: curve(minute),
    };
  }

  MealReaction? last(
    List<Meal> log, {
    Map<String, double> eating = const {'Pasta': 60, 'Sauce': 10},
    Map<int, int> Function(DateTime, DateTime)? from,
  }) => MealMemory(
    log: log,
    readings: from ?? readings,
  ).lastLike(meal(now, eating));

  test('reports the peak, the low and the units of the split', () {
    final pasta = meal(yesterday, {'pasta': 65, 'Salad': 5});
    final part = meal(
      yesterday.add(const Duration(minutes: 15)),
      {},
      bolus: 1.5,
      splitOf: pasta.logKey,
    );
    final reaction = last([pasta, part])!;
    expect(reaction.units, 6.5);
    expect((reaction.start, reaction.peak, reaction.lowest), (120, 200, 90));
    expect(reaction.peakAfter.inMinutes, 60);
    expect(reaction.watched, MealReaction.window);
  });

  test('other foods, another size or typed carbs are not the same meal', () {
    expect(
      last([
        meal(yesterday, {'Pizza': 70}),
      ]),
      isNull,
    );
    expect(
      last([
        meal(yesterday, {'Pasta': 30, 'Sauce': 5}),
      ]),
      isNull,
    );
    expect(last([meal(yesterday, {}, typed: 70)]), isNull);
    expect(
      last([
        meal(yesterday, {'Pasta': 30}, typed: 40),
      ]),
      isNull,
    );
  });

  test('a treated low stays visible, the rise after it does not', () {
    final reaction = last([
      meal(yesterday, {'Pasta': 70}),
      meal(yesterday.add(const Duration(minutes: 125)), {'Juice': 15}),
    ])!;
    expect(reaction.lowest, 90);
    expect(reaction.watched.inMinutes, 125);
  });

  test('a meal still under way or with a hole in its readings is skipped', () {
    final older = meal(now.subtract(const Duration(days: 2)), {'Pasta': 70});
    final recent = meal(now.subtract(const Duration(hours: 1)), {'Pasta': 70});
    expect(last([older, recent])!.meal, older);
    expect(
      last(
        [older],
        from: (from, to) => readings(from, to)
          ..removeWhere(
            (minute, _) =>
                (curve(minute - from.millisecondsSinceEpoch ~/ 60000)) == 200,
          ),
      ),
      isNull,
    );
    expect(last([older], from: (_, _) => {}), isNull);
  });
}

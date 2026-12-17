import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/meal_place.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';

/// The canteen case the feature was asked for: lunch at the same place at about
/// the same time on most weekdays is a routine, and nothing weaker is.
void main() {
  const lectureHall = MealPlace(50.7272, 7.0851);
  const home = MealPlace(50.7532, 7.1132);

  late List<Meal> meals;
  late Map<int, MealPlace> places;

  setUp(() {
    meals = [];
    places = {};
  });

  /// 2026-12-07 is a Monday.
  void eat(int day, int hour, int minute, double carbs, MealPlace? place) {
    final meal = Meal(
      time: DateTime(2026, 12, day, hour, minute),
      carbs: carbs,
      glucoseMgdl: 120,
      bolus: carbs / 20,
      entries: const [],
    );
    meals.add(meal);
    if (place != null) {
      places[meal.logKey] = place;
    }
  }

  List<MealRoutine> routines() => MealRoutineFinder(places).find(meals);

  test('weekday lunch at the same place becomes one routine', () {
    eat(7, 11, 47, 70, lectureHall);
    eat(8, 11, 43, 70, lectureHall);
    eat(9, 12, 14, 26, lectureHall);
    eat(10, 11, 55, 100, lectureHall);
    eat(11, 10, 57, 73, home);

    final found = routines().single;

    expect(found.weekend, isFalse);
    expect(found.days, 4);
    expect(found.minuteOfDay, 11 * 60 + 51);
    expect(found.carbs, 70);
  });

  test('the same time at another place is not the same routine', () {
    eat(7, 11, 45, 70, lectureHall);
    eat(8, 11, 45, 70, lectureHall);
    eat(9, 11, 45, 70, home);
    eat(10, 11, 45, 70, home);

    expect(routines(), isEmpty);
  });

  test('a time that only fits on a minority of days is not a routine', () {
    eat(7, 20, 0, 60, home);
    eat(8, 20, 10, 60, home);
    eat(9, 20, 5, 60, home);
    for (final day in [10, 11, 14, 15, 16]) {
      eat(day, 18, 0, 60, home);
      eat(day, 21, 30, 60, home);
    }

    expect(
      routines().where((routine) => routine.minuteOfDay ~/ 60 == 20),
      isEmpty,
    );
  });

  test('weekend meals do not fill up a weekday routine', () {
    eat(5, 11, 45, 70, lectureHall);
    eat(6, 11, 45, 70, lectureHall);
    eat(7, 11, 45, 70, lectureHall);
    eat(8, 11, 45, 70, lectureHall);

    expect(routines(), isEmpty);
  });

  test('a dessert right after a meal does not start a meal of its own', () {
    for (final day in [7, 8, 9]) {
      eat(day, 20, 0, 60, home);
      eat(day, 20, 40, 30, home);
    }

    final found = routines().single;

    expect(found.minuteOfDay, 20 * 60);
    expect(found.carbs, 60);
  });

  test('meals without a known place are left out', () {
    eat(7, 11, 45, 70, null);
    eat(8, 11, 45, 70, null);
    eat(9, 11, 45, 70, null);

    expect(routines(), isEmpty);
  });
}

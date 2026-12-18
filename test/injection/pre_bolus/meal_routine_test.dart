import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/eating_log.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine_finder.dart';
import 'package:insulink/src/place/place_history.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';

/// What the offer rests on: of the days the user was there at that time and had
/// not eaten yet, how many had a meal after it.
void main() {
  const lectureHall = GeoPlace(50.1000, 7.1000);
  const home = GeoPlace(50.2000, 7.2000);
  const lead = Duration(minutes: 20);

  /// 2026-12-18 is a Friday, 2026-12-19 a Saturday.
  final friday = DateTime(2026, 12, 18, 9);
  final saturday = DateTime(2026, 12, 19, 7);

  late List<Meal> meals;
  late List<PlaceStay> stays;

  setUp(() {
    meals = [
      Meal(
        time: DateTime(2026, 12, 1),
        carbs: 0,
        glucoseMgdl: 120,
        bolus: 0.5,
        entries: const [],
      ),
    ];
    stays = [];
  });

  void be(GeoPlace place, int day, int fromHour, int toHour) => stays.add(
    PlaceStay(
      place,
      DateTime(2026, 12, day, fromHour).millisecondsSinceEpoch,
      DateTime(2026, 12, day, toHour).millisecondsSinceEpoch,
    ),
  );

  void eat(int day, int hour, int minute, double carbs) => meals.add(
    Meal(
      time: DateTime(2026, 12, day, hour, minute),
      carbs: carbs,
      glucoseMgdl: 120,
      bolus: carbs / 20,
      entries: const [],
    ),
  );

  List<MealRoutine> routines(
    DateTime now, {
    Duration ahead = lead,
    int weeks = 12,
  }) => MealRoutineFinder(
    places: PlaceHistory(stays),
    eating: EatingLog.of(meals),
    lead: ahead,
    window: Duration(days: 7 * weeks),
    now: now,
  ).find();

  test('lunch on most days at the lecture hall is a routine', () {
    for (final (day, minute, carbs) in [
      (14, 10, 50.0),
      (15, 0, 60.0),
      (16, 20, 90.0),
    ]) {
      be(lectureHall, day, 9, 13);
      eat(day, 12, minute, carbs);
    }

    final found = routines(friday).single;

    expect(found.minuteOfDay, 12 * 60 + 10);
    expect(found.carbs, 60);
    expect(found.offerOn(friday, lead), DateTime(2026, 12, 18, 11, 50));
  });

  /// Dinner at home on every evening spent at home. The evenings out used to
  /// count against it, and it was never found.
  test('days spent elsewhere do not count against a routine', () {
    for (final day in [7, 9, 14]) {
      be(home, day, 17, 22);
      eat(day, 20, 10, 60);
    }
    for (final day in [8, 10, 11, 15, 16]) {
      be(lectureHall, day, 17, 22);
      eat(day, 18, 0, 60);
    }

    final times = routines(friday).map((one) => one.minuteOfDay);

    expect(times, contains(20 * 60 + 10));
  });

  test('days there without a meal do', () {
    for (final day in [7, 8, 9, 10, 11, 14, 15]) {
      be(home, day, 17, 22);
    }
    for (final day in [7, 9, 14]) {
      eat(day, 20, 10, 60);
    }

    expect(routines(friday), isEmpty);
  });

  test('an evening the user had eaten already says nothing', () {
    for (final day in [7, 9, 14]) {
      be(home, day, 17, 22);
      eat(day, 20, 0, 60);
    }
    for (final day in [8, 10, 11, 15]) {
      be(home, day, 17, 22);
      eat(day, 19, 10, 60);
    }

    final times = routines(friday).map((one) => one.minuteOfDay);

    expect(times, contains(20 * 60));
  });

  /// Works Tuesday to Saturday: the breakfast before work is no reason to
  /// offer insulin on Sunday or Monday, and Saturday is no day off.
  test('a breakfast before work does not wake the user on a day off', () {
    for (var day = 1; day <= 17; day++) {
      final working =
          DateTime(2026, 12, day).weekday != DateTime.sunday &&
          DateTime(2026, 12, day).weekday != DateTime.monday;
      be(home, day, 0, working ? 8 : 23);
      if (working) {
        be(lectureHall, day, 9, 17);
        be(home, day, 18, 23);
        eat(day, 7, 30, 40);
      }
    }

    final saturday = routines(DateTime(2026, 12, 19, 5)).single;

    expect(saturday.minuteOfDay, 7 * 60 + 30);
    expect(saturday.weekdays, {2, 3, 4, 5, 6});
    expect(routines(DateTime(2026, 12, 20, 5)), isEmpty);
    expect(routines(DateTime(2026, 12, 21, 5)), isEmpty);
  });

  test('without a known home every day is alike', () {
    for (final day in [11, 12, 13, 14]) {
      be(home, day, 17, 22);
      eat(day, 20, 0, 60);
    }

    expect(routines(friday).single.weekdays, MealRoutine.everyDay);
    expect(routines(saturday), hasLength(1));
  });

  test('the place is the one at the lead the user chose', () {
    for (final day in [14, 15, 16]) {
      be(home, day, 9, 11);
      be(lectureHall, day, 12, 13);
      eat(day, 12, 10, 60);
    }

    final early = routines(friday, ahead: const Duration(minutes: 70)).single;
    final late = routines(friday, ahead: const Duration(minutes: 5)).single;

    expect(early.place.isNear(home), isTrue);
    expect(late.place.isNear(lectureHall), isTrue);
  });

  test('a dessert does not start a meal, an unknown place is left out', () {
    for (final day in [14, 15, 16]) {
      be(home, day, 17, 22);
      eat(day, 20, 0, 60);
      eat(day, 20, 40, 30);
      eat(day, 11, 45, 70);
    }

    final found = routines(friday).single;

    expect(found.minuteOfDay, 20 * 60);
    expect(found.carbs, 60);
  });

  group('how far back', () {
    const friends = GeoPlace(50.4000, 7.4000);
    final start = DateTime(2026, 9, 21);

    void dinnerAt(GeoPlace place, DateTime day, int hour, {bool eaten = true}) {
      stays.add(
        PlaceStay(
          place,
          DateTime(day.year, day.month, day.day, 17).millisecondsSinceEpoch,
          DateTime(day.year, day.month, day.day, 22).millisecondsSinceEpoch,
        ),
      );
      if (eaten) {
        meals.add(
          Meal(
            time: DateTime(day.year, day.month, day.day, hour),
            carbs: 60,
            glucoseMgdl: 120,
            bolus: 3,
            entries: const [],
          ),
        );
      }
    }

    void inOrder() =>
        stays.sort((first, second) => first.fromMs.compareTo(second.fromMs));

    setUp(() {
      meals.add(
        Meal(
          time: start,
          carbs: 0,
          glucoseMgdl: 120,
          bolus: 0.5,
          entries: const [],
        ),
      );
    });

    test('a place visited every few weeks is found in a long window only', () {
      for (final day in [
        DateTime(2026, 10, 9),
        DateTime(2026, 11, 6),
        DateTime(2026, 12, 4),
      ]) {
        dinnerAt(friends, day, 19);
      }
      inOrder();

      expect(routines(friday, weeks: 12).single.place.isNear(friends), isTrue);
      expect(routines(friday, weeks: 4), isEmpty);
    });

    /// The old timetable: every evening at 19:00 until mid November, then at
    /// 21:00. At a place the user is at daily only the new one may be left.
    test('an everyday place forgets what is over, long window or not', () {
      for (
        var day = DateTime(2026, 10, 5);
        day.isBefore(friday);
        day = DateTime(day.year, day.month, day.day + 1)
      ) {
        dinnerAt(home, day, day.isBefore(DateTime(2026, 11, 20)) ? 19 : 21);
      }
      inOrder();

      final times = routines(friday, weeks: 12).map((one) => one.minuteOfDay);

      expect(times, [21 * 60]);
    });
  });
}

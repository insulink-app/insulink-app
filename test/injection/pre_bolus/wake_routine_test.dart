import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/eating_log.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine_finder.dart';
import 'package:insulink/src/injection/pre_bolus/wake_ups.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/place_history.dart';

/// A meal can follow getting up instead of the clock. Every time, place and
/// value here is invented.
void main() {
  const home = GeoPlace(50.2000, 7.2000);
  const office = GeoPlace(50.1000, 7.1000);
  const lead = Duration(minutes: 20);

  /// 2026-12-18 is a Friday; the days before it are weekdays of two weeks.
  final friday = DateTime(2026, 12, 18, 6);
  const weekdays = [7, 8, 9, 10, 11, 14, 15, 16, 17];

  late List<Meal> meals;
  late List<PlaceStay> stays;
  late Map<DateTime, DateTime> wakes;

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
    wakes = {};
  });

  void be(GeoPlace place, int day, int fromHour, int toHour) => stays.add(
    PlaceStay(
      place,
      DateTime(2026, 12, day, fromHour).millisecondsSinceEpoch,
      DateTime(2026, 12, day, toHour).millisecondsSinceEpoch,
    ),
  );

  void eat(DateTime time, double carbs) => meals.add(
    Meal(
      time: time,
      carbs: carbs,
      glucoseMgdl: 120,
      bolus: carbs / 20,
      entries: const [],
    ),
  );

  void wakeUp(int day, int hour, int minute) =>
      wakes[DateTime(2026, 12, day)] = DateTime(2026, 12, day, hour, minute);

  List<MealRoutine> routines() => MealRoutineFinder(
    places: PlaceHistory(stays),
    eating: EatingLog.of(meals),
    wakeUps: WakeUps(wakes),
    lead: lead,
    window: const Duration(days: 84),
    now: friday,
  ).find();

  /// Wake-ups between 06:00 and 09:30, one per weekday.
  const mornings = [
    (6, 0),
    (7, 30),
    (9, 0),
    (6, 40),
    (8, 20),
    (7, 0),
    (9, 30),
    (6, 20),
    (8, 0),
  ];

  test('breakfast half an hour after getting up follows the morning', () {
    for (final (index, day) in weekdays.indexed) {
      final (hour, minute) = mornings[index];
      be(home, day, 0, 11);
      wakeUp(day, hour, minute);
      eat(DateTime(2026, 12, day, hour, minute + 28 + index % 3 * 3), 40);
    }

    final breakfast = routines().single;

    expect(breakfast.followsWakeUp, isTrue);
    expect(breakfast.afterWakeMinutes, 31);
    expect(breakfast.wakeSpan, (from: 6 * 60, to: 9 * 60 + 30));
    expect((breakfast.eatenDays, breakfast.askedDays), (9, 9));
  });

  test('lunch at noon stays on the clock however the morning went', () {
    for (final (index, day) in weekdays.indexed) {
      final (hour, minute) = mornings[index];
      be(office, day, 9, 17);
      wakeUp(day, hour, minute);
      eat(DateTime(2026, 12, day, 12, index % 3 * 5), 70);
    }

    final lunch = routines().single;

    expect(lunch.followsWakeUp, isFalse);
    expect(lunch.minuteOfDay, 12 * 60 + 5);
  });

  test('a steady morning stays on the clock: it needs no band', () {
    for (final (index, day) in weekdays.indexed) {
      be(home, day, 0, 11);
      wakeUp(day, 7, 0);
      eat(DateTime(2026, 12, day, 7, 30 + index % 3 * 4), 40);
    }

    expect(routines().single.followsWakeUp, isFalse);
  });

  group('placed on a day', () {
    const breakfast = MealRoutine(
      minuteOfDay: 8 * 60,
      carbs: 40,
      place: home,
      afterWakeMinutes: 30,
      wakeSpan: (from: 6 * 60, to: 9 * 60 + 30),
    );

    test('moves with the wake-up', () {
      final placed = breakfast.on(DateTime(2026, 12, 18, 8, 50))!;

      expect(placed.minuteOfDay, 9 * 60 + 20);
      expect(placed.offerOn(friday, lead), DateTime(2026, 12, 18, 9));
    });

    test('is not there before the user is up', () {
      expect(breakfast.on(null), isNull);
    });

    test('a short night awake is no morning', () {
      expect(breakfast.on(DateTime(2026, 12, 18, 3, 10)), isNull);
      expect(breakfast.on(DateTime(2026, 12, 18, 10, 30)), isNull);
    });

    test('a clock routine is the same every day', () {
      const lunch = MealRoutine(minuteOfDay: 12 * 60, carbs: 70, place: office);

      expect(lunch.on(null), same(lunch));
    });
  });
}

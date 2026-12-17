import '../../nutrition/meal/meal.dart';
import 'eating_log.dart';
import 'meal_place.dart';
import 'place_history.dart';

/// A meal the user keeps eating around the same time when they are at the same
/// place (`docs/PRE_BOLUS.md`).
class MealRoutine {
  const MealRoutine({
    required this.minuteOfDay,
    required this.carbs,
    required this.place,
  });

  /// The usual start, minutes after local midnight (median of the meals).
  final int minuteOfDay;

  /// The usual size in grams (median of the meals).
  final double carbs;

  /// Where the user is when the offer for it comes.
  final MealPlace place;

  /// The moment the offer opens on the day of [day].
  DateTime offerOn(DateTime day, Duration lead) =>
      DateTime(day.year, day.month, day.day, 0, minuteOfDay - lead.inMinutes);
}

/// One meal start and where the user was when its offer would have come.
class _RoutineSample {
  _RoutineSample(Meal meal, this.place)
    : minute = meal.time.hour * 60 + meal.time.minute,
      carbs = meal.carbs;

  final int minute;
  final double carbs;
  final MealPlace place;

  bool matches(_RoutineSample anchor) =>
      (minute - anchor.minute).abs() <= MealRoutineFinder.slotMinutes &&
      place.isNear(anchor.place);
}

/// Finds the [MealRoutine]s that hold on the kind of day [now] is.
///
/// Meal starts near each other in time and place are the candidates. Each is
/// then put to the question the offer stands for: of the days the user was at
/// that place at that time and had not eaten yet, on how many did a meal
/// follow? Days spent elsewhere say nothing about it and do not count.
///
/// ponytail: minutes do not wrap past midnight. Greedy clustering is O(n²) on
/// at most [MealStore.cap] meals.
class MealRoutineFinder {
  const MealRoutineFinder({
    required this.places,
    required this.lead,
    required this.now,
  });

  final PlaceHistory places;

  /// How long before the meal the offer comes.
  final Duration lead;
  final DateTime now;

  static const int slotMinutes = 30;

  /// A routine has to have happened this often, on any day.
  static const int minDays = 3;

  /// And this often on days of today's kind, weekday or weekend: one early
  /// Sunday breakfast is no reason to offer insulin on a Saturday.
  static const int minDaysAlike = 2;

  /// And on this share of the matching days of today's kind.
  static const double minShare = 0.5;

  static const int lookbackDays = 14;

  /// How much later than usual a meal may come and still be the one offered.
  static const Duration grace = Duration(minutes: 30);

  List<MealRoutine> find(List<Meal> meals) {
    final eating = EatingLog(meals);
    final samples = _samples(eating);
    final routines = <MealRoutine>[];
    while (samples.isNotEmpty) {
      final members = _biggestCluster(samples);
      if (members.length < minDays) {
        break;
      }
      final routine = _routineOf(members);
      if (_holds(routine, eating)) {
        routines.add(routine);
      }
      samples.removeWhere(members.contains);
    }
    return routines;
  }

  List<_RoutineSample> _samples(EatingLog eating) {
    final today = DateTime(now.year, now.month, now.day);
    final oldest = DateTime(now.year, now.month, now.day - lookbackDays);
    return [
      for (final meal in eating.starts)
        if (meal.time.isBefore(today) && !meal.time.isBefore(oldest))
          if (places.placeAt(meal.time.subtract(lead)) case final place?)
            _RoutineSample(meal, place),
    ];
  }

  List<_RoutineSample> _biggestCluster(List<_RoutineSample> samples) => samples
      .map((anchor) => samples.where((one) => one.matches(anchor)).toList())
      .reduce((best, next) => next.length > best.length ? next : best);

  bool _holds(MealRoutine routine, EatingLog eating) {
    final days = [
      for (var back = 1; back <= lookbackDays; back++)
        DateTime(now.year, now.month, now.day - back),
    ].where((day) => _wouldOffer(routine, day, eating)).toList();
    final eaten = days.where((day) => _ate(routine, day, eating));
    final alike = days.where((day) => _isWeekend(day) == _isWeekend(now));
    final eatenAlike = eaten.where((day) => _isWeekend(day) == _isWeekend(now));
    return eaten.length >= minDays &&
        eatenAlike.length >= minDaysAlike &&
        eatenAlike.length >= minShare * alike.length;
  }

  bool _wouldOffer(MealRoutine routine, DateTime day, EatingLog eating) {
    final moment = routine.offerOn(day, lead);
    final since = eating.since;
    final place = places.placeAt(moment);
    return since != null &&
        since.isBefore(moment) &&
        place != null &&
        place.isNear(routine.place) &&
        !eating.ateBefore(moment);
  }

  bool _ate(MealRoutine routine, DateTime day, EatingLog eating) =>
      eating.mealWithin(routine.offerOn(day, lead), lead + grace);

  bool _isWeekend(DateTime day) => day.weekday >= DateTime.saturday;

  MealRoutine _routineOf(List<_RoutineSample> members) => MealRoutine(
    minuteOfDay: _median(members.map((sample) => sample.minute)).round(),
    carbs: _median(members.map((sample) => sample.carbs)),
    place: members.first.place,
  );

  double _median(Iterable<num> values) {
    final sorted = values.toList()..sort();
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle].toDouble()
        : (sorted[middle - 1] + sorted[middle]) / 2;
  }
}

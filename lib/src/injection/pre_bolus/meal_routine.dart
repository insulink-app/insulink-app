import '../../nutrition/meal/meal.dart';
import 'meal_place.dart';

/// A meal the user keeps eating at the same place around the same time, on
/// weekdays or on weekends (`docs/PRE_BOLUS.md`).
class MealRoutine {
  const MealRoutine({
    required this.weekend,
    required this.minuteOfDay,
    required this.carbs,
    required this.place,
    required this.days,
  });

  final bool weekend;

  /// The usual start, minutes after local midnight (median of the meals).
  final int minuteOfDay;

  /// The usual size in grams (median of the meals).
  final double carbs;

  /// Where the user was [MealRoutineFinder.lead] before those meals.
  final MealPlace place;

  /// On how many days it happened.
  final int days;

  /// Stable within a day, so one routine is offered once a day.
  String get key => '${weekend ? 'weekend' : 'weekday'}-$minuteOfDay';
}

/// One meal start with a known place, the raw material of a routine.
class _RoutineSample {
  _RoutineSample(Meal meal, this.place)
    : day = DateTime(meal.time.year, meal.time.month, meal.time.day),
      weekend = meal.time.weekday >= DateTime.saturday,
      minute = meal.time.hour * 60 + meal.time.minute,
      carbs = meal.carbs;

  final DateTime day;
  final bool weekend;
  final int minute;
  final double carbs;
  final MealPlace place;

  bool matches(_RoutineSample anchor) =>
      weekend == anchor.weekend &&
      (minute - anchor.minute).abs() <= MealRoutineFinder.slotMinutes &&
      place.isNear(anchor.place);
}

/// Finds [MealRoutine]s in the meal log.
///
/// A meal START counts: the first meal of at least [minCarbs] after
/// [startGap] without one, so a dessert does not open a routine of its own. A
/// routine needs [minDays] days and has to happen on at least [minShare] of the
/// days of its kind (weekday or weekend) that have any placed meal at all, so a
/// time that only fits now and then is not one.
///
/// ponytail: minutes do not wrap past midnight; nobody eats a routine meal at
/// 23:50 and 00:10. Greedy clustering, best anchor first, is O(n²) on at most
/// [MealStore.cap] meals.
class MealRoutineFinder {
  const MealRoutineFinder(this._places);

  final Map<int, MealPlace> _places;

  static const double minCarbs = 20;
  static const Duration startGap = Duration(minutes: 90);
  static const int slotMinutes = 30;
  static const int minDays = 3;
  static const double minShare = 0.5;

  /// How long before the usual start the offer comes, and the moment a meal's
  /// place is read at: by then the user is where the offer has to find them,
  /// which for the canteen is the lecture hall, not the canteen.
  static const Duration lead = Duration(minutes: 20);

  List<MealRoutine> find(List<Meal> meals) {
    final all = _samples(meals);
    final samples = [...all];
    final routines = <MealRoutine>[];
    while (samples.isNotEmpty) {
      final members = _bestCluster(samples);
      if (!_isRoutine(members, all)) {
        break;
      }
      routines.add(_routineOf(members));
      samples.removeWhere(members.contains);
    }
    return routines;
  }

  List<_RoutineSample> _samples(List<Meal> meals) => [
    for (final meal in _starts(meals))
      if (_places[meal.logKey] case final place?) _RoutineSample(meal, place),
  ];

  Iterable<Meal> _starts(List<Meal> meals) {
    final sized = meals.where((meal) => meal.carbs >= minCarbs).toList()
      ..sort((first, second) => first.time.compareTo(second.time));
    return [
      for (var index = 0; index < sized.length; index++)
        if (index == 0 ||
            sized[index].time.difference(sized[index - 1].time) > startGap)
          sized[index],
    ];
  }

  List<_RoutineSample> _bestCluster(List<_RoutineSample> samples) {
    final clusters = samples.map(
      (anchor) => samples.where((sample) => sample.matches(anchor)).toList(),
    );
    return clusters.reduce(
      (best, next) => _dayCount(next) > _dayCount(best) ? next : best,
    );
  }

  bool _isRoutine(List<_RoutineSample> members, List<_RoutineSample> all) {
    final weekend = members.first.weekend;
    final observed = all.where((sample) => sample.weekend == weekend);
    final days = _dayCount(members);
    return days >= minDays && days >= minShare * _dayCount(observed);
  }

  MealRoutine _routineOf(List<_RoutineSample> members) => MealRoutine(
    weekend: members.first.weekend,
    minuteOfDay: _median(members.map((sample) => sample.minute)).round(),
    carbs: _median(members.map((sample) => sample.carbs)),
    place: members.first.place,
    days: _dayCount(members),
  );

  int _dayCount(Iterable<_RoutineSample> samples) =>
      samples.map((sample) => sample.day).toSet().length;

  double _median(Iterable<num> values) {
    final sorted = values.toList()..sort();
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle].toDouble()
        : (sorted[middle - 1] + sorted[middle]) / 2;
  }
}

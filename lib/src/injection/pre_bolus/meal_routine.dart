import 'eating_log.dart';
import '../../place/geo_place.dart';
import '../../place/place_history.dart';
import 'place_routines.dart';

/// A meal the user keeps eating around the same time when they are at the same
/// place (`docs/PRE_BOLUS.md`).
class MealRoutine {
  const MealRoutine({
    required this.minuteOfDay,
    required this.carbs,
    required this.place,
    this.eatenDays = 0,
    this.askedDays = 0,
  });

  /// The usual start, minutes after local midnight (median of the meals).
  final int minuteOfDay;

  /// The usual size in grams (median of the meals).
  final double carbs;

  /// Where the user is when the offer for it comes.
  final GeoPlace place;

  /// On how many days of this kind a meal followed, out of those it was looked
  /// for on. What the routine rests on, for showing it.
  final int eatenDays;
  final int askedDays;

  /// The moment the offer opens on the day of [day].
  DateTime offerOn(DateTime day, Duration lead) =>
      DateTime(day.year, day.month, day.day, 0, minuteOfDay - lead.inMinutes);
}

/// One meal start and where the user was when its offer would have come.
class RoutineSample {
  const RoutineSample(this.meal, this.place);

  final EatenMeal meal;
  final GeoPlace place;

  int get minute => meal.time.hour * 60 + meal.time.minute;
}

/// Finds the [MealRoutine]s that hold on weekdays or on weekends ([weekend], the
/// kind of day [now] is when left out), looking back at most [window]. Each place is judged by itself ([PlaceRoutines]).
class MealRoutineFinder {
  MealRoutineFinder({
    required this.places,
    required this.eating,
    required this.lead,
    required this.window,
    required this.now,
    bool? weekend,
  }) : weekend = weekend ?? now.weekday >= DateTime.saturday;

  final PlaceHistory places;
  final EatingLog eating;

  /// How long before the meal the offer comes.
  final Duration lead;
  final Duration window;
  final DateTime now;
  final bool weekend;

  List<MealRoutine> find() => [
    for (final samples in _byPlace())
      ...PlaceRoutines(finder: this, samples: samples).find(),
  ];

  /// Today at midnight, and the first day of the window.
  DateTime get today => DateTime(now.year, now.month, now.day);
  DateTime get windowStart =>
      DateTime(now.year, now.month, now.day - window.inDays);

  /// The samples of the window grouped by place, the newest one first.
  List<List<RoutineSample>> _byPlace() {
    final groups = <List<RoutineSample>>[];
    for (final sample in _samples().reversed) {
      final known = groups
          .where((group) => group.first.place.isNear(sample.place))
          .firstOrNull;
      known == null ? groups.add([sample]) : known.add(sample);
    }
    return groups;
  }

  List<RoutineSample> _samples() => [
    for (final meal in eating.starts)
      if (meal.time.isBefore(today) && !meal.time.isBefore(windowStart))
        if (places.placeAt(meal.time.subtract(lead)) case final place?)
          RoutineSample(meal, place),
  ];
}

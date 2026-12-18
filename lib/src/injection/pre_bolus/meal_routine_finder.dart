import 'eating_log.dart';
import '../../place/place_history.dart';
import 'meal_routine.dart';
import 'place_routines.dart';
import 'routine_cluster.dart';
import 'wake_ups.dart';

/// Finds the [MealRoutine]s that hold on weekdays or on weekends ([weekend], the
/// kind of day [now] is when left out), looking back at most [window]. Each
/// place is judged by itself ([PlaceRoutines]); [wakeUps] lets a routine follow
/// the morning instead of the clock.
class MealRoutineFinder {
  MealRoutineFinder({
    required this.places,
    required this.eating,
    required this.lead,
    required this.window,
    required this.now,
    this.wakeUps = const WakeUps.none(),
    bool? weekend,
  }) : weekend = weekend ?? now.weekday >= DateTime.saturday;

  final PlaceHistory places;
  final EatingLog eating;
  final WakeUps wakeUps;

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
          RoutineSample(meal, place, wake: wakeUps.on(meal.time)),
  ];
}

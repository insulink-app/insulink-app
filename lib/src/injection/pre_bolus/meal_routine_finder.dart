import 'eating_log.dart';
import '../../place/away_days.dart';
import '../../place/place_history.dart';
import 'meal_routine.dart';
import 'place_routines.dart';
import 'routine_cluster.dart';
import 'wake_ups.dart';

/// Finds the [MealRoutine]s that hold on away days or on days at home
/// ([away], the kind of day [now] is when left out), looking back at most
/// [window]. Which weekdays are which is learned from the places
/// ([AwayDays]), never taken from the calendar. Each place is judged by itself
/// ([PlaceRoutines]); [wakeUps] lets a routine follow the morning instead of
/// the clock.
class MealRoutineFinder {
  MealRoutineFinder({
    required this.places,
    required this.eating,
    required this.lead,
    required this.window,
    required this.now,
    this.wakeUps = const WakeUps.none(),
    bool? away,
  }) : awayDays = AwayDays(places, today: now),
       _askedAway = away;

  final PlaceHistory places;
  final EatingLog eating;
  final WakeUps wakeUps;

  /// How long before the meal the offer comes.
  final Duration lead;
  final Duration window;
  final DateTime now;
  final AwayDays awayDays;
  final bool? _askedAway;

  late final bool away = _askedAway ?? awayDays.isAwayOn(now.weekday);

  /// The weekdays of the kind looked at.
  late final Set<int> weekdays = awayDays.weekdays(away: away);

  /// Whether [day] is of the kind looked at.
  bool isAlike(DateTime day) => weekdays.contains(day.weekday);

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

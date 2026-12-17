import '../../place/geo_place.dart';
import 'meal_routine.dart';

/// The routines at one place.
///
/// Meals near each other in time are the candidates. Each is then put to the
/// question the offer stands for: of the days the user was there at that time
/// and had not eaten yet, on how many did a meal follow? Days spent elsewhere
/// say nothing about it and do not count.
///
/// How far back that looks depends on the place. Somewhere the user is most
/// days, the last [recentVisits] visits are about two weeks, and last month's
/// timetable no longer counts. Somewhere they are twice a month the same number
/// of visits fills the whole window the user chose.
///
/// ponytail: minutes do not wrap past midnight.
class PlaceRoutines {
  const PlaceRoutines({required this.finder, required this.samples});

  final MealRoutineFinder finder;

  /// The meal starts at this place, never empty, the newest first.
  final List<RoutineSample> samples;

  static const int slotMinutes = 30;
  static const int recentVisits = 10;

  /// Looked back on at any place, when the window allows it.
  static const int recentDays = 14;

  /// A routine has to have happened this often, on any day.
  static const int minDays = 3;

  /// And this often on days of the asked kind, weekday or weekend: one early
  /// Sunday breakfast is no reason to offer insulin on a Saturday.
  static const int minDaysAlike = 2;

  /// And on this share of the matching days of that kind.
  static const double minShare = 0.5;

  /// How much later than usual a meal may come and still be the one offered.
  static const Duration grace = Duration(minutes: 30);

  GeoPlace get _place => samples.first.place;

  List<MealRoutine> find() {
    final since = _since();
    final days = [
      for (final day in finder.places.daysAt(_place))
        if (day.isBefore(finder.today) && !day.isBefore(since)) day,
    ];
    final open = [
      for (final sample in samples)
        if (!sample.meal.time.isBefore(since)) sample,
    ];
    final routines = <MealRoutine>[];
    while (open.length >= minDays) {
      final members = _biggestCluster(open);
      if (_proven(_routineOf(members), days) case final routine?) {
        routines.add(routine);
      }
      open.removeWhere(members.contains);
    }
    return routines;
  }

  /// The first day that counts at this place.
  DateTime _since() {
    final today = finder.today;
    final visits = [
      for (final day in finder.places.daysAt(_place))
        if (day.isBefore(today) && _isAlike(day)) day,
    ];
    if (visits.length < recentVisits) {
      return finder.windowStart;
    }
    final recent = DateTime(today.year, today.month, today.day - recentDays);
    final visit = visits[visits.length - recentVisits];
    final since = visit.isBefore(recent) ? visit : recent;
    return since.isBefore(finder.windowStart) ? finder.windowStart : since;
  }

  List<RoutineSample> _biggestCluster(List<RoutineSample> open) => open
      .map(
        (anchor) => [
          for (final sample in open)
            if ((sample.minute - anchor.minute).abs() <= slotMinutes) sample,
        ],
      )
      .reduce((best, next) => next.length > best.length ? next : best);

  /// [routine] with the days it rests on, or null when they do not carry it.
  MealRoutine? _proven(MealRoutine routine, List<DateTime> days) {
    final asked = days.where((day) => _wouldOffer(routine, day)).toList();
    final eaten = asked.where((day) => _ate(routine, day));
    final eatenAlike = eaten.where(_isAlike).length;
    final askedAlike = asked.where(_isAlike).length;
    final holds =
        eaten.length >= minDays &&
        eatenAlike >= minDaysAlike &&
        eatenAlike >= minShare * askedAlike;
    if (!holds) {
      return null;
    }
    return MealRoutine(
      minuteOfDay: routine.minuteOfDay,
      carbs: routine.carbs,
      place: routine.place,
      eatenDays: eatenAlike,
      askedDays: askedAlike,
    );
  }

  bool _wouldOffer(MealRoutine routine, DateTime day) {
    final moment = routine.offerOn(day, finder.lead);
    final since = finder.eating.since;
    final place = finder.places.placeAt(moment);
    return since != null &&
        since.isBefore(moment) &&
        place != null &&
        place.isNear(_place) &&
        !finder.eating.ateBefore(moment);
  }

  bool _ate(MealRoutine routine, DateTime day) => finder.eating.mealWithin(
    routine.offerOn(day, finder.lead),
    finder.lead + grace,
  );

  bool _isAlike(DateTime day) =>
      (day.weekday >= DateTime.saturday) == finder.weekend;

  MealRoutine _routineOf(List<RoutineSample> members) => MealRoutine(
    minuteOfDay: _median(members.map((sample) => sample.minute)).round(),
    carbs: _median(members.map((sample) => sample.meal.carbs)),
    place: _place,
  );

  double _median(Iterable<num> values) {
    final sorted = values.toList()..sort();
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle].toDouble()
        : (sorted[middle - 1] + sorted[middle]) / 2;
  }
}

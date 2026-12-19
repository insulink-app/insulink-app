import '../../place/geo_place.dart';
import 'meal_routine.dart';
import 'meal_routine_finder.dart';
import 'routine_cluster.dart';

/// The routines at one place.
///
/// Meals near each other in time are the candidates. Each is then put to the
/// question the offer stands for: of the days the user was there at that time
/// and had not eaten yet, on how many did a meal follow? Days spent elsewhere
/// say nothing about it and do not count.
///
/// How far back that looks depends on the place. Somewhere the user is most
/// days, the last [recentVisits] visits on days of the asked kind are about
/// two weeks, and last month's timetable no longer counts. Somewhere they are twice a month the same number
/// of visits fills the whole window the user chose.
///
/// A candidate is counted on the clock or from getting up, whichever gathers
/// the meals more tightly ([RoutineClusterSearch]). One that follows the
/// wake-up is asked only on days with a wake-up it would have followed.
///
/// ponytail: minutes do not wrap past midnight.
class PlaceRoutines {
  const PlaceRoutines({required this.finder, required this.samples});

  final MealRoutineFinder finder;

  /// The meal starts at this place, never empty, the newest first.
  final List<RoutineSample> samples;

  static const int recentVisits = 10;

  /// Looked back on at any place, when the window allows it.
  static const int recentDays = 14;

  /// A routine has to have happened this often, on any day.
  static const int minDays = 3;

  /// And this often on days of the asked kind, away or at home: one late
  /// breakfast on a day off is no reason to offer insulin on another one.
  static const int minDaysAlike = 2;

  /// And on this share of the matching days of that kind.
  static const double minShare = 0.5;

  /// How much later than usual a meal may come and still be the one offered.
  static const Duration grace = Duration(minutes: 30);

  GeoPlace get _place => samples.first.place;

  List<MealRoutine> find() {
    final visited = finder.places.daysAt(_place);
    final since = _since(visited);
    final days = [
      for (final day in visited)
        if (day.isBefore(finder.today) && !day.isBefore(since)) day,
    ];
    final open = [
      for (final sample in samples)
        if (!sample.meal.time.isBefore(since)) sample,
    ];
    final routines = <MealRoutine>[];
    while (open.length >= minDays) {
      final cluster = RoutineClusterSearch(open).biggest;
      if (_proven(cluster.routineAt(_place), days) case final routine?) {
        routines.add(routine);
      }
      open.removeWhere(cluster.members.contains);
    }
    return routines;
  }

  /// The first day that counts at this place, off the days [visited] there.
  DateTime _since(List<DateTime> visited) {
    final today = finder.today;
    final visits = [
      for (final day in visited)
        if (day.isBefore(today) && finder.isAlike(day)) day,
    ];
    if (visits.length < recentVisits) {
      return finder.windowStart;
    }
    final recent = DateTime(today.year, today.month, today.day - recentDays);
    final visit = visits[visits.length - recentVisits];
    final since = visit.isBefore(recent) ? visit : recent;
    return since.isBefore(finder.windowStart) ? finder.windowStart : since;
  }

  /// [routine] with the days it rests on, or null when they do not carry it.
  MealRoutine? _proven(MealRoutine routine, List<DateTime> days) {
    final asked = [
      for (final day in days)
        if (_offerOn(routine, day) case final moment? when _wouldOffer(moment))
          (day: day, moment: moment),
    ];
    final eaten = asked.where((one) => _ate(one.moment));
    final eatenAlike = eaten.where((one) => finder.isAlike(one.day)).length;
    final askedAlike = asked.where((one) => finder.isAlike(one.day)).length;
    final holds =
        eaten.length >= minDays &&
        eatenAlike >= minDaysAlike &&
        eatenAlike >= minShare * askedAlike;
    if (!holds) {
      return null;
    }
    return routine.copyWith(
      eatenDays: eatenAlike,
      askedDays: askedAlike,
      weekdays: finder.weekdays,
    );
  }

  /// When the offer would have opened on [day], null when it had no morning
  /// to follow.
  DateTime? _offerOn(MealRoutine routine, DateTime day) =>
      routine.on(finder.wakeUps.on(day))?.offerOn(day, finder.lead);

  bool _wouldOffer(DateTime moment) {
    final since = finder.eating.since;
    final place = finder.places.placeAt(moment);
    return since != null &&
        since.isBefore(moment) &&
        place != null &&
        place.isNear(_place) &&
        !finder.eating.ateBefore(moment);
  }

  bool _ate(DateTime moment) =>
      finder.eating.mealWithin(moment, finder.lead + grace);
}

import '../../nutrition/meal/meal.dart';
import '../../sport/sport_store.dart';
import 'eating_log.dart';
import 'meal_place.dart';
import 'meal_routine.dart';
import 'place_history.dart';

/// Keeps the two histories the routines are read off, and the routines.
///
/// Reading the location log and weeks of history is too much for every tick, so
/// both are brought up to date once an hour. Today never counts towards a
/// routine, so nothing is missed in between.
class RoutineSource {
  PlaceHistory? _places;
  EatingLog? _eating;
  List<MealRoutine> _routines = const [];
  ({DateTime at, Duration lead, Duration window})? _found;

  static const Duration _refresh = Duration(hours: 1);

  Future<List<MealRoutine>> routines(
    List<Meal> meals, {
    required Duration lead,
    required Duration window,
    required DateTime now,
  }) async {
    if (_isCurrent(lead, window, now)) {
      return _routines;
    }
    _routines = MealRoutineFinder(
      places: await _readPlaces(now),
      eating: await _readEating(meals, now),
      lead: lead,
      window: window,
      now: now,
    ).find();
    _found = (at: now, lead: lead, window: window);
    return _routines;
  }

  /// Where the user is, off the newest fixes.
  Future<MealPlace?> placeNow(DateTime now) async =>
      (await _readPlaces(now)).placeAt(now);

  bool _isCurrent(Duration lead, Duration window, DateTime now) {
    final found = _found;
    return found != null &&
        found.lead == lead &&
        found.window == window &&
        found.at.day == now.day &&
        now.difference(found.at).abs() < _refresh;
  }

  Future<PlaceHistory> _readPlaces(DateTime now) async {
    const store = PlaceHistoryStore();
    final log = await const SportStore().loadLocationLog();
    final known = _places ?? await store.load();
    final history = known.extendedWith(log, now: now);
    await store.save(history);
    return _places = history;
  }

  Future<EatingLog> _readEating(List<Meal> meals, DateTime now) async {
    const store = EatingLogStore();
    final known = _eating ?? await store.load();
    final log = known.extendedWith(meals).prunedAt(now);
    await store.save(log);
    return _eating = log;
  }
}

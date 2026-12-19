import 'dart:isolate';

import '../../nutrition/meal/meal.dart';
import '../../place/named_place.dart';
import '../../place/place_history_source.dart';
import 'eating_log.dart';
import '../../place/geo_place.dart';
import 'meal_routine.dart';
import 'meal_routine_finder.dart';
import 'switched_off_routines.dart';
import '../../place/place_history.dart';
import '../../place/place_now.dart';
import 'wake_up_source.dart';

/// Keeps the two histories the routines are read off, and the routines.
///
/// Reading the location log and weeks of history is too much for every tick, so
/// both are brought up to date once an hour, and the search runs in an isolate
/// of its own (`docs/PERFORMANCE.md`). Today never counts towards a
/// routine, so nothing is missed in between. Today's wake-up is read on every
/// call while a routine follows it.
class RoutineSource {
  final WakeUpSource _wakeUps = WakeUpSource();
  EatingLog? _eating;
  List<MealRoutine> _routines = const [];
  ({DateTime at, Duration lead, Duration window, String named})? _found;

  static const Duration _refresh = Duration(hours: 1);

  /// The routines as they stand today: one that follows the wake-up at
  /// today's wake-up, or left out until the user is up. One the user switched
  /// off is left out, read fresh on every call so the switch acts at once.
  Future<List<MealRoutine>> routines(
    List<Meal> meals, {
    required Duration lead,
    required Duration window,
    required DateTime now,
  }) async {
    final off = await SwitchedOffRoutines.load();
    final learned = [
      for (final routine in await _learned(
        meals,
        lead: lead,
        window: window,
        now: now,
      ))
        if (!off.isOff(routine)) routine,
    ];
    final wake = learned.any((routine) => routine.followsWakeUp)
        ? await _wakeUps.today(now)
        : null;
    return [for (final routine in learned) ?routine.on(wake)];
  }

  Future<List<MealRoutine>> _learned(
    List<Meal> meals, {
    required Duration lead,
    required Duration window,
    required DateTime now,
  }) async {
    final named = await const NamedPlaceStore().raw();
    if (_isCurrent(lead, window, named, now)) {
      return _routines;
    }
    final places = await _readPlaces(now);
    final eating = await _readEating(meals, now);
    final wakeUps = await _wakeUps.history(window: window, now: now);
    _routines = await Isolate.run(
      () => MealRoutineFinder(
        places: places,
        eating: eating,
        wakeUps: wakeUps,
        lead: lead,
        window: window,
        now: now,
      ).find(),
    );
    _found = (at: now, lead: lead, window: window, named: named);
    return _routines;
  }

  /// Where the user is, off the newest fixes or the place slept at
  /// ([PlaceNow]).
  Future<GeoPlace?> placeNow(DateTime now) async =>
      PlaceNow(await _readPlaces(now)).at(now);

  bool _isCurrent(Duration lead, Duration window, String named, DateTime now) {
    final found = _found;
    return found != null &&
        found.lead == lead &&
        found.window == window &&
        found.named == named &&
        found.at.day == now.day &&
        now.difference(found.at).abs() < _refresh;
  }

  Future<PlaceHistory> _readPlaces(DateTime now) async {
    const source = PlaceHistorySource();
    const store = PlaceHistoryStore();
    final history = await source.read(now);
    await store.save(history);
    if (source.hasAccount) {
      await store.markBackfilled();
    }
    return history.namedBy(await const NamedPlaceStore().load());
  }

  Future<EatingLog> _readEating(List<Meal> meals, DateTime now) async {
    const store = EatingLogStore();
    final known = _eating ?? await store.load();
    final log = known.extendedWith(meals).prunedAt(now);
    await store.save(log);
    return _eating = log;
  }
}

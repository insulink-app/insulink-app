import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../cgm/service/alarms.dart';
import '../../nutrition/meal/meal.dart';
import '../../nutrition/meal/meal_store.dart';
import '../../profile/bolus/profile_bolus_state.dart';
import '../../profile/glucose/profile_glucose_state.dart';
import '../../profile/notifications/notification_setting.dart';
import '../../pump/loop/loop_glucose.dart';
import '../../pump/pod_store.dart';
import '../../sport/sport_store.dart';
import '../carbs_on_board.dart';
import '../insulin_on_board.dart';
import 'meal_place.dart';
import 'meal_routine.dart';
import 'open_pre_bolus.dart';
import 'pre_bolus_planner.dart';

/// The pre-bolus offer and its "no meal yet" warning, on the service's
/// watchdog tick (`docs/PRE_BOLUS.md`). Off unless the user turned it on
/// ([NotificationSetting.preBolus]).
///
/// The location log is the expensive read, so it is only loaded when a
/// routine's offer time has come, and once an hour to keep meal places.
class PreBolusCheck {
  PreBolusCheck(this._alarms, {required this.readGlucose});

  final G7AlarmManager _alarms;
  final Future<LoopGlucose> Function() readGlucose;

  DateTime? _lastRun;
  DateTime? _placesResolvedAt;

  static const Duration _cadence = Duration(minutes: 1);
  static const Duration _placeRefresh = Duration(hours: 1);

  Future<void> tick(DateTime now) async {
    if (_lastRun != null && now.difference(_lastRun!) < _cadence) {
      return;
    }
    _lastRun = now;
    if (!await NotificationSetting.preBolus.load()) {
      return;
    }
    final meals = await const MealStore().loadMeals();
    await _warnUnmatched(meals, now);
    await _maybeOffer(meals, now);
  }

  Future<void> _warnUnmatched(List<Meal> meals, DateTime now) async {
    const store = OpenPreBolusStore();
    final open = await store.load();
    if (open == null || !open.needsWarning(meals, now)) {
      return;
    }
    await _alarms.notifyPreBolusUnmatched(open.units);
    await store.save(open.markWarned());
  }

  Future<void> _maybeOffer(List<Meal> meals, DateTime now) async {
    final open = await const OpenPreBolusStore().load();
    if (open?.waitingEntry(meals, now: now) != null) {
      return;
    }
    final planner = await _planner();
    final routines = MealRoutineFinder(await _places(meals, now)).find(meals);
    final timely = planner.timely(routines, now);
    if (timely.isEmpty || planner.ateRecently(meals, now)) {
      return;
    }
    final here = PlaceLookup(await const SportStore().loadLocationLog());
    final routine = planner.dueAt(timely, here.placeAt(now));
    if (routine == null || await const _OfferedToday().has(routine, now)) {
      return;
    }
    await _offer(planner, routine, meals, now);
  }

  Future<void> _offer(
    PreBolusPlanner planner,
    MealRoutine routine,
    List<Meal> meals,
    DateTime now,
  ) async {
    final glucose = await readGlucose();
    final pod = await PodStore.open();
    if (!pod.hasPod || !planner.glucoseAllows(glucose)) {
      return;
    }
    final offer = planner.offer(
      routine,
      glucose,
      iobUnits: InsulinOnBoard(
        planner.bolus.insulinDuration,
      ).total(meals, pod: pod),
      cobGrams: const CarbsOnBoard().grams(meals),
      now: now,
    );
    if (offer != null && await _alarms.notifyPreBolusOffer(offer)) {
      await const _OfferedToday().mark(routine, now);
    }
  }

  Future<PreBolusPlanner> _planner() async {
    final glucose = await ProfileGlucoseState.load();
    final thresholds = await ProfileGlucoseState.loadThresholds();
    return PreBolusPlanner(
      bolus: await ProfileBolusState.load(),
      targetMgdl: glucose.targetMid,
      lowMgdl: thresholds.low,
    );
  }

  /// Meal places, read fresh off the location log once an hour.
  Future<Map<int, MealPlace>> _places(List<Meal> meals, DateTime now) async {
    const store = MealPlaceStore();
    final resolvedAt = _placesResolvedAt;
    if (resolvedAt != null && now.difference(resolvedAt) < _placeRefresh) {
      return store.load();
    }
    _placesResolvedAt = now;
    final log = await const SportStore().loadLocationLog();
    return store.resolve(meals, PlaceLookup(log));
  }
}

/// Which routines were offered today, so each is offered once a day, across
/// service restarts too.
class _OfferedToday {
  const _OfferedToday();

  static const _key = 'injection.pre_bolus_offered';

  FlutterSecureStorage get _storage => const FlutterSecureStorage();

  Future<bool> has(MealRoutine routine, DateTime now) async =>
      (await _storage.read(key: _key)) == _stamp(routine, now);

  Future<void> mark(MealRoutine routine, DateTime now) =>
      _storage.write(key: _key, value: _stamp(routine, now));

  String _stamp(MealRoutine routine, DateTime now) =>
      '${now.year}-${now.month}-${now.day}|${routine.key}';
}

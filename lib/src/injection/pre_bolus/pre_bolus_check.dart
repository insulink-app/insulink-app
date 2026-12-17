import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../cgm/service/alarms.dart';
import '../../nutrition/meal/meal.dart';
import '../../nutrition/meal/meal_store.dart';
import '../../profile/bolus/profile_bolus_state.dart';
import '../../profile/glucose/profile_glucose_state.dart';
import '../../pump/loop/loop_glucose.dart';
import '../../pump/pod_store.dart';
import '../../sport/sport_store.dart';
import '../carbs_on_board.dart';
import '../insulin_on_board.dart';
import 'eating_log.dart';
import 'meal_routine.dart';
import 'open_pre_bolus.dart';
import 'place_history.dart';
import 'pre_bolus_planner.dart';
import 'pre_bolus_settings.dart';

/// The pre-bolus offer and its "no meal yet" warning, on the service's
/// watchdog tick (`docs/PRE_BOLUS.md`). Offers only once the user turned it on
/// ([PreBolusSettings.enabled]); the warning follows any pre-bolus already
/// given, also after it was turned off.
///
/// The location log is the expensive read, so it is only loaded when a
/// routine's offer time has come, and once an hour to keep the place history.
class PreBolusCheck {
  PreBolusCheck(this._alarms, {required this.readGlucose});

  final G7AlarmManager _alarms;
  final Future<LoopGlucose> Function() readGlucose;

  DateTime? _lastRun;
  DateTime? _placesReadAt;

  static const Duration _cadence = Duration(minutes: 1);
  static const Duration _placeRefresh = Duration(hours: 1);

  Future<void> tick(DateTime now) async {
    if (_lastRun != null && now.difference(_lastRun!) < _cadence) {
      return;
    }
    _lastRun = now;
    final meals = await const MealStore().loadMeals();
    await _warnUnmatched(meals, now);
    if (await PreBolusSettings.enabled.load()) {
      await _maybeOffer(meals, now);
    }
  }

  /// Raises the warning once, and takes it back as soon as a meal was logged
  /// or the pre-bolus was counted for one (the calculator clears the record).
  Future<void> _warnUnmatched(List<Meal> meals, DateTime now) async {
    const store = OpenPreBolusStore();
    final open = await store.load();
    if (open == null || open.mealFollowed(meals)) {
      await _alarms.clearPreBolusUnmatched();
      return;
    }
    if (!open.needsWarning(meals, now)) {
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
    final routines = MealRoutineFinder(
      places: await _places(now),
      lead: planner.lead,
      now: now,
    ).find(meals);
    final timely = planner.timely(routines, now);
    if (timely.isEmpty ||
        EatingLog(meals).ateBefore(now) ||
        await const _LastOffer().isRecent(now)) {
      return;
    }
    final here = (await _readPlaces(now)).placeAt(now);
    final routine = planner.dueAt(timely, here);
    if (routine != null) {
      await _offer(planner, routine, meals, now);
    }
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
      await const _LastOffer().mark(now);
    }
  }

  Future<PreBolusPlanner> _planner() async {
    final glucose = await ProfileGlucoseState.load();
    final thresholds = await ProfileGlucoseState.loadThresholds();
    return PreBolusPlanner(
      bolus: await ProfileBolusState.load(),
      targetMgdl: glucose.targetMid,
      lowMgdl: thresholds.low,
      lead: Duration(minutes: await PreBolusSettings.leadMinutes.load()),
      sharePercent: await PreBolusSettings.sharePercent.load(),
    );
  }

  /// The place history, brought up to date once an hour.
  Future<PlaceHistory> _places(DateTime now) async {
    final readAt = _placesReadAt;
    if (readAt != null && now.difference(readAt) < _placeRefresh) {
      return const PlaceHistoryStore().load();
    }
    return _readPlaces(now);
  }

  Future<PlaceHistory> _readPlaces(DateTime now) async {
    const store = PlaceHistoryStore();
    final log = await const SportStore().loadLocationLog();
    final history = (await store.load()).extendedWith(log, now: now);
    await store.save(history);
    _placesReadAt = now;
    return history;
  }
}

/// When the last offer went up, across service restarts. An offer stays open
/// for minutes only, so a pause longer than that is what makes it come once.
class _LastOffer {
  const _LastOffer();

  static const _key = 'injection.pre_bolus_offered_at';
  static const Duration _pause = Duration(minutes: 90);

  FlutterSecureStorage get _storage => const FlutterSecureStorage();

  Future<bool> isRecent(DateTime now) async {
    final millis = int.tryParse(await _storage.read(key: _key) ?? '');
    return millis != null &&
        now.difference(DateTime.fromMillisecondsSinceEpoch(millis)).abs() <
            _pause;
  }

  Future<void> mark(DateTime now) =>
      _storage.write(key: _key, value: '${now.millisecondsSinceEpoch}');
}

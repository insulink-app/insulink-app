import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../cgm/service/alarms.dart';
import '../../nutrition/meal/meal.dart';
import '../../nutrition/meal/meal_store.dart';
import '../../profile/bolus/profile_bolus_state.dart';
import '../../profile/glucose/profile_glucose_state.dart';
import '../../pump/loop/loop_glucose.dart';
import '../../pump/pod_store.dart';
import '../carbs_on_board.dart';
import '../insulin_on_board.dart';
import 'eating_log.dart';
import 'meal_routine.dart';
import 'open_pre_bolus.dart';
import 'pre_bolus_planner.dart';
import 'pre_bolus_settings.dart';
import 'pre_bolus_snooze.dart';
import 'routine_source.dart';

/// The pre-bolus offer and its "no meal yet" warning, on the service's
/// watchdog tick (`docs/PRE_BOLUS.md`). Offers only once the user turned it on
/// ([PreBolusSettings.enabled]); the warning follows any pre-bolus already
/// given, also after it was turned off.
class PreBolusCheck {
  PreBolusCheck(this._alarms, {required this.readGlucose});

  final G7AlarmManager _alarms;
  final Future<LoopGlucose> Function() readGlucose;
  final RoutineSource _source = RoutineSource();

  DateTime? _lastRun;

  static const Duration _cadence = Duration(minutes: 1);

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
    if (await _handleSnooze(planner, meals, now)) {
      return;
    }
    final routines = await _source.routines(
      meals,
      lead: planner.lead,
      window: Duration(days: 7 * await PreBolusSettings.windowWeeks.load()),
      now: now,
    );
    final timely = planner.timely(routines, now);
    if (timely.isEmpty ||
        EatingLog.of(meals).ateBefore(now) ||
        await const _LastOffer().isRecent(now)) {
      return;
    }
    final routine = planner.dueAt(timely, await _source.placeNow(now));
    if (routine != null) {
      await _offer(planner, routine, meals, now);
    }
  }

  /// Brings an offer back that was put off, once its time has come. Where the
  /// user is does not matter then: they said themselves that the meal is still
  /// coming. Returns whether one is pending, so no other offer goes up beside it.
  Future<bool> _handleSnooze(
    PreBolusPlanner planner,
    List<Meal> meals,
    DateTime now,
  ) async {
    const store = PreBolusSnoozeStore();
    final snooze = await store.load();
    if (snooze?.dueAt == null) {
      return false;
    }
    if (snooze!.isOver(now) || EatingLog.of(meals).ateBefore(now)) {
      await store.clear();
      return false;
    }
    if (snooze.isDue(now)) {
      await _offer(planner, snooze.routine, meals, now);
    }
    return true;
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
      await const PreBolusSnoozeStore().save(PreBolusSnooze(routine: routine));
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

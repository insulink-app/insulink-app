import '../account_event_log.dart';
import 'package:flutter/foundation.dart';

import '../../injection/bolus_delivery.dart';
import '../../injection/bolus_failure_log.dart';
import '../../injection/eat_timer/eat_timer_journal.dart';
import '../../injection/eat_timer/eat_timer_settings.dart';
import '../../injection/pending_meal_bolus.dart';
import '../../injection/pre_bolus/open_pre_bolus.dart';
import '../../injection/pre_bolus/pre_bolus_settings.dart';
import '../../injection/pre_bolus/pre_bolus_snooze.dart';
import '../../nutrition/meal/meal.dart';
import '../../nutrition/meal/meal_store.dart';
import '../../nutrition/nutrition_sync.dart';
import '../../profile/bolus/profile_bolus_state.dart';
import '../../pump/pod_connection.dart';
import '../../pump/pod_controller.dart';
import '../../pump/pod_store.dart';
import '../../pump/service/pod_monitor.dart';
import 'advisory_action.dart';
import 'advisory_delivery.dart';
import 'alarms.dart';

/// Carries out the countermeasures the user accepted from a pre-warning
/// notification. Runs in the service isolate as soon as the tap lands
/// (`AdvisoryRequestWatch`), because the action-tap isolate that took the tap
/// has neither storage nor a radio.
///
/// **Every outcome is reported back as a notification, including the failures.**
/// The user tapped a button on a locked phone and will see nothing else; a tap
/// that produced no insulin must never look like one that did, and an exception
/// in here must not be the difference between "it worked" and silence.
class AdvisoryActionRunner {
  const AdvisoryActionRunner(this._alarms);

  final G7AlarmManager _alarms;

  /// Apply everything buffered since the last run. Cheap (one existence check)
  /// when nothing was tapped.
  ///
  /// A lapsed offer ([AdvisoryRequest.isStale]) is refused and SAID so. The
  /// user pressed a button on a locked phone and will see nothing else, so a
  /// tap that produced no insulin must never look like one that did — the same
  /// rule the failure paths below follow.
  /// Returns whether anything was applied, so the caller can tell the UI to
  /// re-read — a delivery the app knows nothing about is one the user would
  /// only learn of from a notification they may never see.
  Future<bool> run() async {
    var applied = false;
    for (final request in await const AdvisoryActionStore().drain()) {
      applied = true;
      if (request.isStale) {
        await const AccountEventLog().record('notification_action_expired');
        await _alarms.notifyAdvisoryOutcome('alarm.advisory.expired', const []);
        continue;
      }
      await _apply(request);
    }
    return applied;
  }

  /// One request, with anything it throws turned into a message rather than an
  /// unhandled error in an unawaited future.
  Future<void> _apply(AdvisoryRequest request) async {
    try {
      if (request.isMealBolus) {
        await _deliverMealBolus(request);
      } else if (request.isPreBolus) {
        await _deliverPreBolus(request);
      } else if (request.isSnooze) {
        await _snoozePreBolus(request);
      } else if (request.isBolus) {
        await _deliverBolus(request);
      } else {
        await _logCarbs(request);
      }
    } catch (error) {
      debugPrint('advisory action failed: $error');
      await const AccountEventLog().record('notification_action_failed');
      await _alarms.notifyAdvisoryOutcome('alarm.advisory.failed', const []);
    }
  }

  /// Log the rescue carbs the user said they ate. No insulin, so nothing here
  /// can suppress a later dose.
  Future<void> _logCarbs(AdvisoryRequest request) async {
    await _logMeal(request, carbs: request.amount, bolus: 0, byPump: false);
    await _alarms.notifyAdvisoryOutcome('alarm.advisory.carbs_logged', [
      request.amount.round(),
    ]);
  }

  /// Deliver the dose of a photographed meal, unless it has been dealt with
  /// since: a bolus confirmed in the app clears the record, so a button still
  /// standing in the shade must not deliver that meal a second time. The record
  /// goes first, so a delivery that throws cannot be tapped into a second dose.
  Future<void> _deliverMealBolus(AdvisoryRequest request) async {
    const store = PendingMealBolusStore();
    final pending = await store.load();
    if (pending == null) {
      await _alarms.notifyAdvisoryOutcome('alarm.meal_bolus.handled', const []);
      return;
    }
    await store.clear();
    await _deliverBolus(request, meal: pending.meal);
  }

  /// Deliver a pre-bolus and keep it as credit for the meal it was offered
  /// for ([OpenPreBolus]), so the calculator does not dose those carbs again.
  ///
  /// Refused when a meal was logged since the offer: that meal already has its
  /// bolus, and this one would dose the same carbs a second time.
  Future<void> _deliverPreBolus(AdvisoryRequest request) async {
    final meals = await const MealStore().loadMeals();
    if (meals.any(
      (meal) =>
          meal.carbs >= OpenPreBolus.mealCarbs && meal.time.isAfter(request.at),
    )) {
      await _alarms.notifyAdvisoryOutcome('alarm.pre_bolus.handled', const []);
      return;
    }
    final logged = await _deliverBolus(
      request,
      doneKey: 'alarm.pre_bolus.done',
    );
    if (logged != null) {
      await const OpenPreBolusStore().save(
        OpenPreBolus(
          mealKey: logged.logKey,
          units: logged.bolus,
          at: logged.time,
        ),
      );
    }
  }

  /// Put the pre-bolus offer off. Nothing is said: the notification is gone and
  /// comes back by itself (`PreBolusCheck`).
  Future<void> _snoozePreBolus(AdvisoryRequest request) async {
    const store = PreBolusSnoozeStore();
    final minutes = await PreBolusSettings.snoozeMinutes.load();
    final offered = await store.load();
    if (offered != null) {
      await store.save(
        offered.until(request.at.add(Duration(minutes: minutes))),
      );
    }
  }

  /// Send the suggested dose to the pod and log what the pod confirmed, on
  /// [meal] when it covers one.
  ///
  /// Only ever a PUMP dose. With no pod paired [BolusDelivery] reports
  /// `loggedOnly`, which would write insulin nobody injected into the log and
  /// suppress the next correction through insulin on board, so that case is
  /// refused outright instead. The notification offers this action only while a
  /// pod is paired; this guard covers a pod deactivated in between.
  ///
  /// Returns the logged entry, or null when nothing went in.
  Future<Meal?> _deliverBolus(
    AdvisoryRequest request, {
    Meal? meal,
    String doneKey = 'alarm.advisory.bolus_done',
  }) async {
    final store = await PodStore.open();
    if (!store.hasPod) {
      await _alarms.notifyAdvisoryOutcome(
        'alarm.advisory.bolus_failed',
        const [],
      );
      await const BolusFailureLog().record(
        const BolusDeliveryResult.refused('No pod paired'),
        request.amount,
      );
      return null;
    }
    final delivery = await serviceDelivery(store);
    final outcome = await delivery.deliver(
      request.amount,
      deliveredLastHour: store.bolusUnitsWithin(const Duration(hours: 1)),
    );
    if (outcome.recordedUnits <= 0) {
      await _alarms.notifyAdvisoryOutcome(_failureKey(outcome), const []);
      await const BolusFailureLog().record(outcome, request.amount);
      return null;
    }
    final logged = await _logMeal(
      request,
      carbs: meal?.carbs ?? 0,
      bolus: outcome.recordedUnits,
      byPump: true,
      entries: meal?.entries ?? const [],
      claimsPreBolus: meal != null,
    );
    await const AdvisoryDeliveryStore().record(outcome.recordedUnits);
    await _alarms.notifyAdvisoryOutcome(doneKey, [
      outcome.recordedUnits.toStringAsFixed(2),
    ]);
    await _noteNoEatWait(logged);
    return logged;
  }

  /// A meal dosed from a notification never waits before eating: it does not
  /// go through the calculator (`docs/EAT_TIMER.md`). The event log says so,
  /// like for every other meal without a wait. A meal logged without a
  /// reading carries no glucose there, never a 0 that reads like one.
  Future<void> _noteNoEatWait(Meal meal) async {
    if (meal.carbs <= 0 || !await EatTimerSettings.enabled.load()) {
      return;
    }
    await const EatTimerJournal().skipped('notification', {
      if (meal.glucoseMgdl > 0) 'glucose': '${meal.glucoseMgdl}',
      'carbs': '${meal.carbs.round()}',
      'fat': '${(meal.fat ?? 0).round()}',
      'meal': '${meal.logKey}',
    });
  }

  /// A refusal says no insulin went in; an unknown outcome must NOT say that.
  /// The dose may be in the body, and a user told otherwise could give it a
  /// second time.
  String _failureKey(BolusDeliveryResult outcome) =>
      outcome.status == BolusDeliveryStatus.unknown
      ? 'alarm.advisory.bolus_unknown'
      : 'alarm.advisory.bolus_failed';

  /// The delivery path, wired to the service's patient lease
  /// ([PodMonitor.askedDoseLease]) so it waits for the app to let go of the
  /// link, and capped by the same [ProfileBolusState] ceilings the injection
  /// sheet enforces. [source] is where the dose was asked for, stamped on its
  /// delivery log entry. The caller holds the service's pod gate, which keeps
  /// it apart from the poll and the automation.
  Future<BolusDelivery> serviceDelivery(
    PodStore store, {
    PodDeliverySource source = PodDeliverySource.notification,
  }) async {
    final bolus = await ProfileBolusState.load();
    return BolusDelivery(
      controller: PodController(
        store: store,
        connection: PodConnection(
          store: store,
          lease: PodMonitor.askedDoseLease,
        ),
      ),
      maxBolusUnits: bolus.maxBolus.toDouble(),
      maxUnitsPerHour: bolus.maxBolus.toDouble(),
      source: source,
      byService: true,
    );
  }

  /// Append to the meal log the same way the injection sheet does, then push it
  /// so the entry survives the next pull (which replaces the local log with the
  /// account's). The service then pings the UI (`t: 'meals'`), which re-reads the
  /// log, so what the service wrote here is what the app shows.
  ///
  /// A photographed meal ([claimsPreBolus]) takes over a waiting pre-bolus the
  /// way the calculator does when it confirms one, because its dose was sized
  /// there with that pre-bolus taken off.
  Future<Meal> _logMeal(
    AdvisoryRequest request, {
    required double carbs,
    required double bolus,
    required bool byPump,
    List<MealEntry> entries = const [],
    bool claimsPreBolus = false,
  }) async {
    const store = MealStore();
    final meals = await store.loadMeals();
    final meal = Meal(
      time: DateTime.now(),
      carbs: carbs,
      glucoseMgdl: request.glucoseMgdl,
      bolus: bolus,
      entries: entries,
      deliveredByPump: byPump,
    );
    if (claimsPreBolus) {
      await _claimPreBolus(meals, meal);
    }
    meals.add(meal);
    await store.saveMeals(meals);
    NutritionSync().pushMeals();
    return meal;
  }

  /// Marks the waiting pre-bolus in [meals] as part of [meal]'s dose.
  Future<void> _claimPreBolus(List<Meal> meals, Meal meal) async {
    const store = OpenPreBolusStore();
    final entry = (await store.load())?.waitingEntry(meals);
    if (entry == null) {
      return;
    }
    meals[meals.indexOf(entry)] = entry.copyWith(splitOf: meal.logKey);
    await store.clear();
  }
}

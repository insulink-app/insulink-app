import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:insulink/src/injection/bolus_delivery.dart';
import 'package:insulink/src/injection/bolus_failure_log.dart';
import 'package:insulink/src/injection/stranded_bolus_booking.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';
import 'package:insulink/src/pump/pod_controller.dart';
import 'package:insulink/src/pump/pod_running_bolus.dart';
import 'package:insulink/src/pump/pod_store.dart';

/// Carries a bolus to the pod after the sheet that asked for it has closed.
///
/// The pod takes a few seconds to answer and minutes to deliver, and holding a
/// modal open for that is the wrong trade: the user has confirmed, and what they
/// want next is their overview, not a spinner. So the sheet hands the dose over
/// here and pops, and the overview shows what became of it.
///
/// Lives above the page tree for exactly that reason: it has to outlive the page
/// that started the delivery.
///
/// The meal is written BEFORE the pod answers, carrying its carbs and no insulin.
/// Carbs are certain, insulin is not, and that ordering means a process that dies
/// mid-delivery loses neither: the carbs are already logged, and the dose is
/// recorded only once the pod has named it back.
class BolusDispatcher extends ChangeNotifier {
  BolusDispatcher({
    required this.controller,
    required this.meals,
    this.failureLog = const BolusFailureLog(),
  });

  final PodController controller;
  final MealState meals;

  /// Where a bolus that did not go in is documented.
  final BolusFailureLog failureLog;

  BolusDeliveryResult? _outcome;
  bool _inFlight = false;

  /// Whether a dose is on its way to the pod and has not been answered yet.
  ///
  /// Read from the store as well as from memory, so a bolus left in flight by a
  /// process that died still reads as pending after a restart.
  bool get isSending => _inFlight || controller.store.pendingBolus != null;

  /// Units of the dose currently on its way, or null when none is.
  double? get sendingUnits => _inFlight || controller.store.pendingBolus != null
      ? controller.store.pendingBolus?.programmedUnits
      : null;

  /// The last outcome worth showing: a refusal or an unknown result. Sticky until
  /// dismissed, because it means the meal on file has no insulin against it.
  BolusDeliveryResult? get failure =>
      _outcome != null && _outcome!.needsAttention ? _outcome : null;

  void dismissFailure() {
    _outcome = null;
    notifyListeners();
  }

  /// Sends [units] and, once the pod confirms, writes them onto [meal].
  ///
  /// [opensSplit] marks the first part of a split bolus: should it fail, the
  /// planned rest is dropped too, rather than delivered behind a meal dose the
  /// user may not know went missing.
  ///
  /// [onDelivered] runs once the pod confirmed the dose, and only then.
  ///
  /// Deliberately not awaited by the caller: the page is free to close the moment
  /// this returns. The future is held only so the outcome can be applied.
  void submit({
    required BolusDelivery delivery,
    required double units,
    required double deliveredLastHour,
    required Meal meal,
    bool opensSplit = false,
    Future<void> Function()? onDelivered,
  }) {
    if (_inFlight) {
      return;
    }
    _inFlight = true;
    _outcome = null;
    notifyListeners();
    _run(delivery, units, deliveredLastHour, meal, opensSplit).then((_) {
      if ((_outcome?.recordedUnits ?? 0) > 0) {
        return onDelivered?.call();
      }
    });
  }

  Future<void> _run(
    BolusDelivery delivery,
    double units,
    double deliveredLastHour,
    Meal meal,
    bool opensSplit,
  ) async {
    try {
      final outcome = await delivery.deliver(
        units,
        deliveredLastHour: deliveredLastHour,
      );
      _outcome = outcome;
      if (outcome.recordedUnits > 0) {
        await _recordAgainstMeal(meal, outcome.recordedUnits);
      }
    } catch (error) {
      // Catch-all: an escaping Error would leave this stuck on "sending" with no
      // way for the user to find out what happened. The command may already have
      // reached the pod, so the dose is noted as possibly given, exactly as the
      // delivery path does for an outcome it cannot confirm.
      await _noteUnconfirmed(units);
      _outcome = BolusDeliveryResult.unknown('$error');
    } finally {
      if (opensSplit && (_outcome?.needsAttention ?? false)) {
        await controller.store.clearSplitBolus();
      }
      _inFlight = false;
      notifyListeners();
      await _raiseFailure(units);
    }
  }

  /// Vibrates for an outcome the user has to act on, the sheet that asked for
  /// it being already closed, and hands it to [failureLog]. After the notice
  /// is up, so writing the log never delays the warning.
  Future<void> _raiseFailure(double units) async {
    final outcome = _outcome;
    if (outcome == null || !outcome.needsAttention) {
      return;
    }
    await HapticFeedback.vibrate();
    await failureLog.record(outcome, units);
  }

  /// Writes a confirmed dose onto its meal, and notes it as unattributable when
  /// the meal is no longer there to carry it.
  ///
  /// The meal can be gone: deleted while the pod was still working, or replaced
  /// by a sync pull whose server copy predates it. The insulin went in either
  /// way, so a write that does not land must not end in silence — recorded where
  /// the automation reads it, the loop stops adding basal on top of a dose it
  /// cannot see.
  Future<void> _recordAgainstMeal(Meal meal, double units) async {
    if (await meals.updateMeal(meal, meal.copyWith(bolus: units))) {
      return;
    }
    await _noteUnconfirmed(units);
  }

  /// Puts a confirmed dose onto the [meal] found for it. With no meal left to
  /// carry it, it is noted where the insulin on board still reads it.
  Future<void> _bookConfirmed(Meal? meal, double units) async {
    if (meal == null) {
      await _noteUnconfirmed(units);
      return;
    }
    await _recordAgainstMeal(meal, units);
  }

  /// Records a dose nobody could confirm, so the insulin-on-board every dose
  /// calculation subtracts includes the possibility that it went in.
  Future<void> _noteUnconfirmed(double units) async {
    if (units <= 0) {
      return;
    }
    await controller.store.recordUnconfirmedBolus(
      PodDelivery(
        at: DateTime.now(),
        units: units,
        kind: PodDeliveryKind.bolus,
        source: PodDeliverySource.app,
      ),
    );
  }

  /// How long a pending record the background service wrote counts as still
  /// being sent. A service send is at most three connect attempts with a
  /// backoff between them and a wait for the link, a few minutes at worst. Past
  /// this the service died mid-send, and the record is resolved like the app's.
  static const Duration serviceSendGrace = Duration(minutes: 10);

  /// Whether [pending] is the service's own dose and the service may still be
  /// sending it: a notification dose, a split-bolus part. Resolving it would
  /// report a live dose as lost and note it as possibly given, and the
  /// service's confirmation would then count the same insulin a second time.
  bool _serviceMaySend(PodRunningBolus pending) =>
      controller.store.pendingBolusByService &&
      DateTime.now().difference(pending.startedAt) < serviceSendGrace;

  /// Resolves a dose the app was still sending when it was killed.
  ///
  /// Re-reads the store first: this isolate's copy can still hold a record the
  /// service has long since answered and cleared.
  ///
  /// A dose the delivery log already holds was confirmed by the pod before the
  /// app died, and is put onto its meal as the live path would have done
  /// ([StrandedBolusBooking]). For any other the pod is read: a bolus it reports
  /// running is adopted as exactly that, and anything else is reported as
  /// unknown rather than guessed. An unconfirmed dose is never written onto a
  /// meal here. The app cannot tell how much of it went in, and inventing the
  /// number is the one mistake that would suppress a correction the user needs.
  Future<void> resolveStranded() async {
    if (_inFlight) {
      return;
    }
    await controller.store.reload();
    final pending = controller.store.pendingBolus;
    if (pending == null || _inFlight || _serviceMaySend(pending)) {
      return;
    }
    await controller.store.clearPendingBolus();
    await controller.refreshIfStale();
    await _settleStranded(pending);
    notifyListeners();
    await _raiseFailure(pending.programmedUnits);
  }

  /// Adopts [pending] as running when the pod reports a bolus. Otherwise it is
  /// noted as possibly delivered rather than assumed away: a dose sent before
  /// the app died has had until now to finish, and a finished bolus leaves the
  /// pod looking idle.
  Future<void> _settleStranded(PodRunningBolus pending) async {
    final booking = StrandedBolusBooking(controller.store, meals, pending);
    if (booking.wasConfirmed) {
      await _bookConfirmed(await booking.meal(), pending.programmedUnits);
      _outcome = null;
      return;
    }
    final status = controller.status;
    if (status != null &&
        (status.delivery.isBolusing || status.bolusPulsesRemaining > 0)) {
      await controller.store.startRunningBolus(pending);
      _outcome = null;
      return;
    }
    await _noteUnconfirmed(pending.programmedUnits);
    _outcome = const BolusDeliveryResult.unknownBecause('pump.bolus.stranded');
  }
}

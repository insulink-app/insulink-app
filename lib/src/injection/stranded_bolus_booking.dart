import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';
import 'package:insulink/src/pump/pod_running_bolus.dart';
import 'package:insulink/src/pump/pod_store.dart';

/// What the books already say about a bolus the app was sending when it died.
///
/// The pending record is cleared last, after the pod's answer has been written
/// to the delivery log and before the dose is put onto its meal. An app closed
/// in that gap left a dose the pod had confirmed looking like one nobody could
/// vouch for: it was noted as possibly given on top of the confirmed entry, the
/// meal kept 0 U, and the same insulin was on the books twice as soon as the
/// user filled in the meal by hand. The delivery log settles it: an entry for
/// this dose means the pod named it back.
class StrandedBolusBooking {
  const StrandedBolusBooking(this.store, this.meals, this.pending);

  final PodStore store;
  final MealState meals;
  final PodRunningBolus pending;

  /// How long before the send a meal may have been logged. The dose can wait
  /// behind a micro bolus or a bolus the user chose to follow, which takes
  /// minutes for a large one.
  static const Duration mealWindow = Duration(minutes: 15);

  static const double _unitTolerance = 0.001;

  /// Whether the pod confirmed this dose before the app died.
  bool get wasConfirmed => store.deliveryLog.any(
    (entry) =>
        entry.kind == PodDeliveryKind.bolus &&
        !entry.at.isBefore(pending.startedAt) &&
        (entry.units - pending.programmedUnits).abs() < _unitTolerance,
  );

  /// The meal still waiting for this dose: the newest one logged as dosed by
  /// the pump that carries no insulin yet, or null when it is gone.
  Future<Meal?> meal() async {
    await meals.reload();
    return meals.meals.where(_awaitsDose).firstOrNull;
  }

  bool _awaitsDose(Meal meal) =>
      meal.deliveredByPump &&
      meal.bolus == 0 &&
      !meal.time.isAfter(pending.startedAt) &&
      pending.startedAt.difference(meal.time) < mealWindow;
}

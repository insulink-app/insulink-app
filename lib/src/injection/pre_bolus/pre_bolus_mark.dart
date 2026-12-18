import '../../nutrition/meal/meal.dart';
import 'open_pre_bolus.dart';

/// A bolus typed on the calculator, marked by hand as a pre-bolus for a meal
/// still to come (`docs/PRE_BOLUS.md`).
///
/// It leaves the same [OpenPreBolus] record a tapped offer leaves, so the next
/// meal takes it off, the "no meal yet" warning comes and it lapses exactly
/// like the offer's dose.
class PreBolusMark {
  const PreBolusMark({
    required this.carbs,
    required this.units,
    required this.split,
    required this.open,
    required this.meals,
  });

  final double carbs;
  final double units;

  /// Whether the dose is split: a pre-bolus goes in at once.
  final bool split;

  /// The record already kept, if any.
  final OpenPreBolus? open;
  final List<Meal> meals;

  /// Only a dose given at once can be one, and not while another pre-bolus
  /// waits: there is one record, and replacing it would hand the first dose's
  /// carbs to the meal a second time. Carbs typed in only size the dose: the
  /// meal is logged when it is eaten ([loggedCarbs]).
  bool get allowed => units > 0 && !split && open?.waitingEntry(meals) == null;

  /// What the dose is for when not marked: a meal with carbs typed in, else a
  /// correction.
  bool get forMeal => carbs > 0;

  /// The record for [entry], the carb-free log entry this dose was written as.
  OpenPreBolus record(Meal entry) =>
      OpenPreBolus(mealKey: entry.logKey, units: units, at: entry.time);

  /// Keeps [entry] as the open pre-bolus.
  Future<void> keep(Meal entry) =>
      const OpenPreBolusStore().save(record(entry));
}

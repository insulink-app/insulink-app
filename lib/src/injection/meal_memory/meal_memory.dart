import 'dart:math';

import 'package:insulink/src/injection/meal_memory/meal_reaction.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';

/// Finds the last time the user ate much the same as now
/// (`docs/MEAL_MEMORY.md`).
///
/// Two meals are alike when foods of the same name bring most of the carbs in
/// both and the totals are close. A meal of typed carbs has no foods and
/// resembles nothing.
class MealMemory {
  const MealMemory({required this.log, required this.readings});

  final List<Meal> log;

  /// The glucose readings in a range, mg/dL by epoch minute in time order.
  final Map<int, int> Function(DateTime from, DateTime to) readings;

  /// The share of the carbs that has to come from the same foods.
  static const _sameFoods = 0.7;

  /// How far apart the totals may be, as the smaller over the larger.
  static const _sameSize = 0.7;

  /// The newest meal like [draft] whose glucose is known.
  MealReaction? lastLike(Meal draft) {
    final alike = log.where((meal) => _alike(draft, meal)).toList()
      ..sort((first, second) => second.time.compareTo(first.time));
    for (final meal in alike) {
      final end = MealReaction.endFor(meal, log);
      if (end.isAfter(draft.time)) {
        continue;
      }
      final reaction = MealReaction.read(
        meal,
        log,
        readings(meal.time, end),
        end,
      );
      if (reaction != null) {
        return reaction;
      }
    }
    return null;
  }

  bool _alike(Meal draft, Meal meal) {
    final larger = max(draft.carbs, meal.carbs);
    if (larger <= 0 || min(draft.carbs, meal.carbs) < larger * _sameSize) {
      return false;
    }
    final now = _shares(draft);
    final then = _shares(meal);
    final shared = now.entries.fold<double>(
      0,
      (sum, food) => sum + min(food.value, then[food.key] ?? 0),
    );
    return shared >= _sameFoods;
  }

  /// The share of the meal's carbs each food brings, by its name. Carbs typed
  /// on top belong to no food and count as a difference.
  Map<String, double> _shares(Meal meal) {
    final listed = meal.entries.fold<double>(
      0,
      (sum, entry) => sum + entry.carbs,
    );
    final total = max(meal.carbs, listed);
    final shares = <String, double>{};
    for (final entry in meal.entries) {
      shares.update(
        entry.name.trim().toLowerCase(),
        (share) => share + entry.carbs / total,
        ifAbsent: () => entry.carbs / total,
      );
    }
    return shares;
  }
}

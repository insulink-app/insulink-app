import '../../nutrition/meal/meal.dart';

/// When the user ate, read off the meal log.
class EatingLog {
  EatingLog(List<Meal> meals)
    : _eaten = meals.where((meal) => meal.carbs >= anyCarbs).toList()
        ..sort((first, second) => first.time.compareTo(second.time)),
      since = meals.isEmpty
          ? null
          : meals
                .map((meal) => meal.time)
                .reduce((first, next) => next.isBefore(first) ? next : first);

  final List<Meal> _eaten;

  /// The oldest logged entry. The log is capped, so before it a missing meal
  /// means nothing.
  final DateTime? since;

  /// Carbs that count as having eaten at all.
  static const double anyCarbs = 10;

  /// Carbs that make a meal worth a pre-bolus.
  static const double mealCarbs = 20;

  /// A meal this recent means the user is eating already.
  static const Duration recent = Duration(minutes: 60);

  /// Meals closer together than this are one, so a dessert is no meal start.
  static const Duration startGap = Duration(minutes: 90);

  /// The first meal of each sitting.
  List<Meal> get starts {
    final meals = _eaten.where((meal) => meal.carbs >= mealCarbs).toList();
    return [
      for (var index = 0; index < meals.length; index++)
        if (index == 0 ||
            meals[index].time.difference(meals[index - 1].time) > startGap)
          meals[index],
    ];
  }

  bool ateBefore(DateTime moment) => _eaten.any(
    (meal) =>
        !meal.time.isAfter(moment) && moment.difference(meal.time) < recent,
  );

  bool mealWithin(DateTime moment, Duration window) => _eaten.any(
    (meal) =>
        meal.carbs >= mealCarbs &&
        meal.time.isAfter(moment) &&
        meal.time.difference(moment) <= window,
  );
}

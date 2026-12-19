/// Whether a meal is likely to reach the blood slower than its insulin acts:
/// a large one empties from the stomach slowly, and fat slows it further. Such
/// a meal gets no head start for the insulin (`docs/EAT_TIMER.md`). The fat
/// limit is also what the split suggestion starts with ([SplitSuggestion]).
class SlowMeal {
  const SlowMeal({required this.carbs, required this.fat});

  static const largeCarbs = 90;
  static const fattyGrams = 30;

  final double carbs;
  final double fat;

  bool get isSlow => carbs >= largeCarbs || fat >= fattyGrams;
}

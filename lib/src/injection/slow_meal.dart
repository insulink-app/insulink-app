/// Whether a meal is likely to reach the blood slower than its insulin acts:
/// a large one empties from the stomach slowly, and fat slows it further. Such
/// a meal gets no head start for the insulin and a hint at the split bolus.
class SlowMeal {
  const SlowMeal({required this.carbs, required this.fat});

  static const double largeCarbs = 90;
  static const double fattyGrams = 30;

  final double carbs;
  final double fat;

  bool get isSlow => carbs >= largeCarbs || fat >= fattyGrams;
}

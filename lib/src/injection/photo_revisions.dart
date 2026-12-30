import 'package:insulink/src/injection/photo_estimate.dart';
import 'package:insulink/src/injection/photo_revision.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';

/// The revisions of earlier meals a photo estimate brought to the bolus
/// calculator, and which of them the user counts into the dose
/// (`docs/PHOTO_REVISION.md`). None is counted until the user says so.
class PhotoRevisions {
  PhotoRevisions.none() : all = const [], _unplaced = const [];

  /// The [estimate]'s revisions that the phone's own log can place
  /// ([PhotoRevision.against]). The others are kept for [report] alone.
  PhotoRevisions.of(PhotoEstimate estimate, List<Meal> meals)
    : all = [
        for (final revision in estimate.revisions) ?revision.against(meals),
      ],
      _unplaced = [
        for (final revision in estimate.revisions)
          if (revision.against(meals) == null) revision,
      ];

  final List<PhotoRevision> all;
  final List<PhotoRevision> _unplaced;
  final Set<int> _counted = {};

  /// The revisions that still change something at [now]: once a meal's
  /// carbohydrates have all arrived there is nothing left to dose for.
  List<PhotoRevision> shown({DateTime? now}) => [
    for (final revision in all)
      if (revision.pendingCarbs(now: now) != 0) revision,
  ];

  bool counts(PhotoRevision revision) => _counted.contains(revision.mealKey);

  void count(PhotoRevision revision, {required bool counted}) {
    if (counted) {
      _counted.add(revision.mealKey);
    } else {
      _counted.remove(revision.mealKey);
    }
  }

  /// The carbohydrates the counted revisions add to the dose at [now], or
  /// take off it when negative.
  int carbs({DateTime? now}) => all
      .where(counts)
      .fold(0, (sum, revision) => sum + revision.pendingCarbs(now: now));

  /// What became of every revision the estimate brought at [now], for the
  /// account's log of AI judgements: the meal, the carbohydrates the phone had
  /// it logged with before any correction, what it was revised to, the grams
  /// still to arrive and whether the user counted them in. One left out is
  /// written down like one counted, and one the phone's log could not place
  /// is named with `placed: false`.
  List<Map<String, Object>> report({DateTime? now}) => [
    for (final revision in all)
      {
        'meal': revision.mealKey,
        'logged_carbs': revision.loggedCarbs,
        'carbs': revision.carbs,
        'pending_carbs': revision.pendingCarbs(now: now),
        'counted': counts(revision),
      },
    for (final revision in _unplaced)
      {'meal': revision.mealKey, 'carbs': revision.carbs, 'placed': false},
  ];

  /// Writes the counted revisions into the log: each earlier meal gets the
  /// carbohydrates it really had, so what is still to arrive of it, the
  /// statistics and the meal memory go by them from now on.
  Future<void> correct(MealState log) async {
    for (final revision in all.where(counts)) {
      final logged = log.meals
          .where((meal) => meal.logKey == revision.mealKey)
          .firstOrNull;
      if (logged != null) {
        await log.updateMeal(logged, logged.copyWith(carbs: revision.carbs));
      }
    }
  }
}

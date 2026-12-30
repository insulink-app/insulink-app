import 'package:insulink/src/injection/carbs_on_board.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';

/// The photo estimate's second look at an earlier photographed meal: the new
/// photo showed that the meal logged under [mealKey] had [carbs] grams of
/// carbohydrates, not the [loggedCarbs] it was dosed for (`insulink-api`
/// `docs/MEAL_PHOTO_ESTIMATE.md`, `docs/PHOTO_REVISION.md`).
///
/// A suggestion: the bolus calculator shows it, and only what the user
/// switches on reaches a dose.
class PhotoRevision {
  const PhotoRevision({
    required this.mealKey,
    required this.name,
    required this.loggedCarbs,
    required this.carbs,
    this.reason = '',
  });

  /// Reads the reply's `revisions`. An entry without the meal's time or the
  /// new carbohydrates is left out, and a reply without the field (an older
  /// server) reads as none.
  static List<PhotoRevision> listFromJson(Object? json) => [
    for (final entry in json is List ? json : const [])
      if (entry case {'time': final int time, 'carbs': final num carbs})
        PhotoRevision(
          mealKey: time,
          name: entry['name'] as String? ?? '',
          loggedCarbs: (entry['logged_carbs'] as num?)?.toDouble() ?? 0,
          carbs: carbs.toDouble(),
          reason: entry['reason'] as String? ?? '',
        ),
  ];

  /// The [Meal.logKey] of the meal this is about.
  final int mealKey;

  /// The meal's short name, as its own estimate named it.
  final String name;
  final double loggedCarbs;
  final double carbs;

  /// One sentence from the model on what the new photo showed.
  final String reason;

  DateTime get mealTime => DateTime.fromMillisecondsSinceEpoch(mealKey);

  /// This revision measured against the phone's own log, or null when [meals]
  /// holds no meal under [mealKey]. Checked here again, not taken on the
  /// server's word: the log may have been edited since the last sync, and the
  /// carbohydrates the meal is logged with HERE are what its dose was for.
  PhotoRevision? against(List<Meal> meals) {
    final logged = meals.where((meal) => meal.logKey == mealKey).firstOrNull;
    if (logged == null) {
      return null;
    }
    return PhotoRevision(
      mealKey: mealKey,
      name: name,
      loggedCarbs: logged.carbs,
      carbs: carbs,
      reason: reason,
    );
  }

  /// Whole grams of the difference that have not reached the blood at [now]:
  /// positive when the meal had more than logged, negative when less.
  ///
  /// Only this part belongs in a dose. What has already arrived is in the
  /// glucose value and with it in the calculator's correction, so counting
  /// the whole difference would charge it twice. Goes by [CarbsOnBoard], the
  /// same absorption the calculator assumes for every logged meal.
  int pendingCarbs({DateTime? now}) =>
      const CarbsOnBoard().grams([_difference], now: now).round();

  Meal get _difference => Meal(
    time: mealTime,
    carbs: carbs - loggedCarbs,
    glucoseMgdl: 0,
    bolus: 0,
    entries: const [],
  );
}

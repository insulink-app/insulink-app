import 'package:insulink/src/injection/photo_absorption.dart';
import 'package:insulink/src/injection/slow_meal.dart';
import 'package:insulink/src/injection/split_bolus_choice.dart';
import 'package:insulink/src/profile/notifications/notification_setting.dart';
import 'package:insulink/src/profile/notifications/notification_threshold.dart';

/// When the bolus calculator suggests a split bolus, and whether it switches
/// the split on by itself (`docs/SPLIT_BOLUS.md`). The user's own settings,
/// read once when the calculator opens.
class SplitSuggestion {
  const SplitSuggestion({
    required this.suggests,
    required this.switchesOn,
    required this.carbsLimit,
    required this.fatLimit,
    required this.split,
  });

  final bool suggests;

  /// Whether a suggestion also switches the split on, as [split].
  final bool switchesOn;
  final int carbsLimit;
  final int fatLimit;
  final SplitBolusChoice split;

  static const enabled = NotificationSetting(
    'split_suggestion',
    'profile.split_suggestion.description',
  );

  /// OFF until chosen: it decides how much insulin goes in at once.
  static const automatic = NotificationSetting(
    'split_suggestion_automatic',
    'profile.split_suggestion.automatic',
    defaultValue: false,
  );

  static const carbs = NotificationThreshold(
    storageKey: 'split_suggestion_carbs',
    labelKey: 'profile.split_suggestion.carbs',
    valueKey: 'profile.split_suggestion.carbs.value',
    defaultValue: SlowMeal.largeCarbs,
    min: 30,
    max: 200,
    step: 10,
  );

  static const fat = NotificationThreshold(
    storageKey: 'split_suggestion_fat',
    labelKey: 'profile.split_suggestion.fat',
    valueKey: 'profile.split_suggestion.fat.value',
    defaultValue: SlowMeal.fattyGrams,
    min: 10,
    max: 100,
    step: 5,
  );

  /// Steps through [SplitBolusChoice.nowPercents] without 0: a split that
  /// nobody tapped always gives a part at once.
  static const nowPercent = NotificationThreshold(
    storageKey: 'split_suggestion_now_percent',
    labelKey: 'profile.split_suggestion.now',
    valueKey: 'profile.split_suggestion.now.value',
    defaultValue: 50,
    min: 25,
    max: 75,
    step: 25,
  );

  /// Steps through [SplitBolusChoice.overMinuteOptions].
  static const overMinutes = NotificationThreshold(
    storageKey: 'split_suggestion_minutes',
    labelKey: 'profile.split_suggestion.over',
    valueKey: 'profile.split_suggestion.over.value',
    defaultValue: 60,
    min: 30,
    max: 120,
    step: 30,
  );

  static const switches = [enabled, automatic];
  static const thresholds = [carbs, fat, nowPercent, overMinutes];

  static Future<SplitSuggestion> load() async => SplitSuggestion(
    suggests: await enabled.load(),
    switchesOn: await automatic.load(),
    carbsLimit: await carbs.load(),
    fatLimit: await fat.load(),
    split: SplitBolusChoice(
      enabled: true,
      nowPercent: await nowPercent.load(),
      overMinutes: await overMinutes.load(),
    ),
  );

  bool suits({required double carbs, required double fat}) =>
      suggests && (carbs >= carbsLimit || fat >= fatLimit);

  /// The split to suggest for a meal, or null for none.
  ///
  /// A photographed meal the model judged ([advice]) goes by that judgement
  /// alone: fast or medium suggests nothing however many carbs it holds, slow
  /// suggests the model's own share and duration. Every other meal goes by
  /// the amount limits ([suits]) with the user's settings.
  SplitBolusChoice? choiceFor({
    required double carbs,
    required double fat,
    PhotoAbsorption? advice,
  }) {
    if (!suggests) {
      return null;
    }
    if (advice != null) {
      return advice.split;
    }
    return suits(carbs: carbs, fat: fat) ? split : null;
  }
}

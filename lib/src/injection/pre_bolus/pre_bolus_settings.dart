import '../../place/place_history.dart';
import '../../profile/notifications/notification_setting.dart';
import '../../profile/notifications/notification_threshold.dart';

/// The user's own settings for the pre-bolus offer (`docs/PRE_BOLUS.md`).
///
/// How early and how much is a therapy choice, so both belong to the user. The
/// limits that keep the offer away from a low are not here: no setting turns
/// them off.
class PreBolusSettings {
  const PreBolusSettings._();

  /// OFF until chosen: it offers insulin.
  static const enabled = NotificationSetting(
    'pre_bolus_offer',
    'profile.pre_bolus.description',
    defaultValue: false,
  );

  /// Minutes between the offer and the usual start of the meal.
  static const leadMinutes = NotificationThreshold(
    storageKey: 'pre_bolus_lead_minutes',
    labelKey: 'profile.pre_bolus.lead',
    valueKey: 'profile.pre_bolus.lead.value',
    defaultValue: 20,
    min: 5,
    max: 45,
    step: 5,
  );

  /// The share of the usual meal's carbs the offer covers, in percent. The rest
  /// comes with the meal, sized for what is actually on the plate.
  static const sharePercent = NotificationThreshold(
    storageKey: 'pre_bolus_share_percent',
    labelKey: 'profile.pre_bolus.share',
    valueKey: 'profile.pre_bolus.share.value',
    defaultValue: 50,
    min: 10,
    max: 100,
    step: 10,
  );

  /// How much later an offer put off from its notification comes back.
  static const snoozeMinutes = NotificationThreshold(
    storageKey: 'pre_bolus_snooze_minutes',
    labelKey: 'profile.pre_bolus.snooze',
    valueKey: 'profile.pre_bolus.snooze.value',
    defaultValue: 15,
    min: 5,
    max: 60,
    step: 5,
  );

  /// How many weeks back routines are looked for. Places the user is at most
  /// days use less of it (`PlaceRoutines`).
  static const windowWeeks = NotificationThreshold(
    storageKey: 'pre_bolus_window_weeks',
    labelKey: 'profile.pre_bolus.window',
    valueKey: 'profile.pre_bolus.window.value',
    defaultValue: 12,
    min: 1,
    max: 26,
  );

  /// What [windowWeeks] can reach at most, and so how long history is kept.
  static const Duration longestWindow = PlaceHistory.kept;

  static const thresholds = [
    leadMinutes,
    sharePercent,
    snoozeMinutes,
    windowWeeks,
  ];
}

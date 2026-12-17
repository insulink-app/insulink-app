import '../../profile/notifications/notification_setting.dart';
import '../../profile/notifications/notification_threshold.dart';

/// The user's own settings for the eat timer (`docs/EAT_TIMER.md`). The limits
/// that end a wait near a low are not here: no setting turns them off.
class EatTimerSettings {
  const EatTimerSettings._();

  /// OFF until chosen: it asks to wait with insulin already acting.
  static const enabled = NotificationSetting(
    'eat_timer',
    'profile.eat_timer.description',
    defaultValue: false,
  );

  /// The longest wait it may ask for, in minutes.
  static const longestWait = NotificationThreshold(
    storageKey: 'eat_timer_max_minutes',
    labelKey: 'profile.eat_timer.longest',
    valueKey: 'profile.eat_timer.longest.value',
    defaultValue: 15,
    min: 5,
    max: 30,
    step: 5,
  );
}

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:insulink/src/profile/tuning/settings_check_reminder.dart';

/// Carries a tap on the weekly suggestions notification to the UI, which opens
/// the suggestions page. The same two halves as `DetectedTrainingTap`: the tap
/// callback for a running app, the launch details for one the tap started.
class SettingsSuggestionsTap {
  /// Whether a tap is waiting to be shown. A notifier, because the tap lands in
  /// a top-level callback with no widget tree, possibly before there is one.
  static final ValueNotifier<bool> requested = ValueNotifier(false);

  /// Whether [response] is a tap on this notification's body.
  static bool matches(NotificationResponse? response) =>
      response?.id == SettingsCheckReminder.notificationId &&
      response?.actionId == null;

  /// Adopts a tap that launched the app. Call after the plugin is initialised
  /// (`DetectedTrainingTap.start` does that).
  static Future<void> adoptLaunch() async {
    final launch = await FlutterLocalNotificationsPlugin()
        .getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true &&
        matches(launch?.notificationResponse)) {
      requested.value = true;
    }
  }
}

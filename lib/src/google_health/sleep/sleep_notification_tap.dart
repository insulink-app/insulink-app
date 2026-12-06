import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:insulink/src/cgm/service/alarms.dart';

/// A tap on the "last night" sleep summary: the user wants to see the night.
///
/// Wired like `DetectedTrainingTap`: UI-free, so `alarms.dart` (service isolate
/// code) can hand the tap over, and `main.dart` decides what opens.
class SleepNotificationTap {
  /// True while a tap waits to open the sleep page. A notifier because the tap
  /// lands in a top-level callback with no widget tree, possibly before there
  /// is one.
  static final ValueNotifier<bool> requested = ValueNotifier(false);

  static void record() {
    requested.value = true;
  }

  /// Adopts a tap that launched the app. Runs after `DetectedTrainingTap.start`,
  /// which already registered this isolate for taps on running notifications.
  static Future<void> start() async {
    final launch = await FlutterLocalNotificationsPlugin()
        .getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;
    if (launch?.didNotificationLaunchApp == true &&
        response?.id == G7AlarmManager.sleepSummaryId &&
        response?.actionId == null) {
      record();
    }
  }
}

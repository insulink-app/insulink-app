import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:insulink/src/injection/background_estimate/meal_estimate_task.dart';
import 'package:insulink/src/localization/locales.dart';

/// Starts the short meal estimate service ([MealEstimateTask]) from the UI,
/// for when no CGM service runs to take the photo. A `dataSync` foreground
/// service: it only uploads and waits, on a quiet channel of its own, with the
/// wake and Wi-Fi locks the CGM service holds, so the screen going off does not
/// stall the request. Started while the camera is in front, as Android demands.
class MealEstimateService {
  const MealEstimateService();

  static const _channelId = 'insulink_meal_estimate';
  static const _serviceId = 257;
  static const _icon = NotificationIcon(
    metaDataName: 'de.insulink.NOTIFICATION_ICON',
  );

  /// Whether the service came up; false leaves the estimate to the UI isolate.
  Future<bool> start(BuildContext context) async {
    final channelName = Locales.string(
      context,
      'injection.photo.service.channel',
    );
    final text = Locales.string(context, 'injection.photo.service.text');
    _init(channelName);
    final result = await FlutterForegroundTask.startService(
      serviceId: _serviceId,
      serviceTypes: const [ForegroundServiceTypes.dataSync],
      notificationTitle: 'Insulink',
      notificationText: text,
      notificationIcon: _icon,
      callback: mealEstimateCallback,
    );
    return result is ServiceRequestSuccess;
  }

  /// The plugin keeps one set of options; the CGM controller sets its own again
  /// before each of its starts, so this one never leaks into its service.
  void _init(String channelName) {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: _channelId,
        channelName: channelName,
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        playSound: false,
        enableVibration: false,
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(30000),
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }
}

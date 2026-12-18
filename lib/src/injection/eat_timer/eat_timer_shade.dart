import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// The eat timer's one notification, seen from the UI isolate
/// (`docs/EAT_TIMER.md`, The notification).
///
/// The service isolate posts it, both the wait and "eat now": its plugin is
/// the one initialised with the alarm channels. The UI only asks for the post
/// and takes the notification away, which needs no initialised plugin.
class EatTimerShade {
  const EatTimerShade();

  /// Shared by the wait and "eat now", so the one replaces the other.
  static const notificationId = 142;

  /// Asks the service to post the wait at once instead of on its next tick.
  static const message = 'eat_timer_changed';

  /// A service that is not running drops it; then there is no wait either,
  /// because nobody could end it ([EatWait]).
  void nudge() => FlutterForegroundTask.sendDataToTask(message);

  /// Takes the wait or "eat now" off the shade once the user is eating.
  Future<void> withdraw() =>
      FlutterLocalNotificationsPlugin().cancel(id: notificationId);
}

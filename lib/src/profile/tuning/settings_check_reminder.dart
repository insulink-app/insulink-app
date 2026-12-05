import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:insulink/src/cgm/cgm_store.dart';
import 'package:insulink/src/localization/service_strings.dart';
import 'package:insulink/src/profile/notifications/notification_setting.dart';
import 'package:insulink/src/profile/silent/profile_silent_state.dart';
import 'package:insulink/src/profile/tuning/settings_check.dart';

/// Once a week, runs both settings suggestions in the service isolate and says
/// so in a notification when either would offer a change. A tap opens the
/// suggestions page (`SettingsSuggestionsTap`). It only ever announces: the
/// proposals are still made and adopted on the page, by hand.
///
/// Driven from the service's watchdog tick, which is the only thing that runs
/// while the phone sleeps; a stamp in storage keeps it to once a week across
/// restarts. See `docs/SETTINGS_SUGGESTIONS.md`.
class SettingsCheckReminder {
  const SettingsCheckReminder([this._storage = const FlutterSecureStorage()]);

  static const stampKey = 'tuning.checked_at';
  static const interval = Duration(days: 7);

  /// Its own id, clear of the alarm ids (100 to 107, 117) and the weekly
  /// statistics summary (120).
  static const notificationId = 125;

  final FlutterSecureStorage _storage;

  /// Whether a week has passed since the last check. The first call ever only
  /// starts the clock, so an update does not greet anybody with a notification.
  @visibleForTesting
  Future<bool> isDue(DateTime now) async {
    final stamp = int.tryParse(await _storage.read(key: stampKey) ?? '');
    if (stamp == null) {
      await _stamp(now);
      return false;
    }
    final last = DateTime.fromMillisecondsSinceEpoch(stamp);
    return now.difference(last) >= interval;
  }

  Future<void> _stamp(DateTime now) =>
      _storage.write(key: stampKey, value: '${now.millisecondsSinceEpoch}');

  /// One watchdog tick: checks when due, and notifies when there is news.
  Future<void> tick(
    CgmStore store,
    FlutterLocalNotificationsPlugin plugin,
  ) async {
    final now = DateTime.now();
    if (!await isDue(now)) {
      return;
    }
    await _stamp(now);
    if (!await _wanted()) {
      return;
    }
    if ((await SettingsCheck.load(store, now)).hasNews) {
      await _notify(plugin);
    }
  }

  Future<bool> _wanted() async =>
      await NotificationSetting.settingsSuggestions.load() &&
      !(await ProfileSilentState.load()).mutesNotifications;

  Future<void> _notify(FlutterLocalNotificationsPlugin plugin) async {
    final strings = ServiceStrings();
    await plugin.show(
      id: notificationId,
      title: await strings.get('settings_suggestions.notification.title'),
      body: await strings.get('settings_suggestions.notification.body'),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'insulink_settings_suggestions',
          await strings.get('settings_suggestions.channel.name'),
          channelDescription: await strings.get(
            'settings_suggestions.channel.desc',
          ),
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
    );
  }
}

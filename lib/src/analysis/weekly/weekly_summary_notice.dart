import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:insulink/src/analysis/weekly/stats_week.dart';
import 'package:insulink/src/analysis/weekly/weekly_figures.dart';
import 'package:insulink/src/analysis/weekly/weekly_summary_text.dart';
import 'package:insulink/src/analysis/weekly/weekly_sources.dart';
import 'package:insulink/src/cgm/cgm_store.dart';
import 'package:insulink/src/localization/service_strings.dart';
import 'package:insulink/src/profile/glucose/profile_glucose_state.dart';
import 'package:insulink/src/profile/notifications/notification_setting.dart';
import 'package:insulink/src/profile/silent/profile_silent_state.dart';

/// The Monday morning summary of the week before, posted from the service
/// isolate's watchdog so it arrives with the app closed. A tap opens the weekly
/// review ([WeeklyStatsTap]).
///
/// Announced once per week: the announced week is persisted, so a restarted
/// service does not post it again. A week without readings, or one the user
/// switched the summary off for, is marked too, so switching it on midweek
/// does not post a stale summary. Silent mode holds it back WITHOUT marking,
/// like the sensor reminders, so it still arrives once silent mode ends.
class WeeklySummaryNotice {
  WeeklySummaryNotice(this._plugin, this._store);

  /// Notification id, clear of the CGM (100..107) and pod (110..117) ids.
  static const id = 120;

  /// The hour on Monday from which the week before is announced.
  static const dueHour = 8;

  static const _announcedKey = 'weekly_summary_announced';

  final FlutterLocalNotificationsPlugin _plugin;
  final CgmStore _store;
  final ServiceStrings _strings = ServiceStrings();
  String? _announced;
  bool _busy = false;

  /// One watchdog tick: posts the summary once it is due and not yet given.
  Future<void> tick(DateTime now) async {
    final week = StatsWeek.lastCompleted(now);
    if (_busy || _announced == week.key || !isDue(now)) {
      return;
    }
    _busy = true;
    try {
      await _announce(week);
    } finally {
      _busy = false;
    }
  }

  /// Whether [now] lies between Monday [dueHour] and the end of Tuesday of
  /// its own week. Past that the summary is stale news: a phone that was off
  /// until Thursday, or a fresh install, waits for the next Monday.
  bool isDue(DateTime now) {
    final monday = StatsWeek.containing(now).start;
    final from = DateTime(monday.year, monday.month, monday.day, dueHour);
    final until = DateTime(monday.year, monday.month, monday.day + 2);
    return !now.isBefore(from) && now.isBefore(until);
  }

  Future<void> _announce(StatsWeek week) async {
    const storage = FlutterSecureStorage();
    _announced = await storage.read(key: _announcedKey);
    if (_announced == week.key) {
      return;
    }
    if ((await ProfileSilentState.load()).mutesNotifications) {
      return;
    }
    if (await NotificationSetting.weeklySummary.load()) {
      await _post(week);
    }
    _announced = week.key;
    await storage.write(key: _announcedKey, value: week.key);
  }

  Future<void> _post(StatsWeek week) async {
    final sources = WeeklySources(
      glucose: await ProfileGlucoseState.load(),
      readings: (span) =>
          _store.archiveRange(span.start, span.lastMinute).values.toList(),
      events: (span) => [
        for (final event in _store.eventsBetween(span.start, span.lastMinute))
          event.type,
      ],
    );
    final body = await WeeklySummaryText(
      _strings,
      sources.glucose,
    ).body(WeeklyFigures(week, sources), WeeklyFigures(week.previous, sources));
    if (body == null) {
      return;
    }
    await _plugin.show(
      id: id,
      title: await _strings.get('analysis.weekly.notification.title'),
      body: body,
      notificationDetails: NotificationDetails(android: await _channel()),
    );
  }

  /// A quiet channel of its own: a weekly summary is worth a glance, never a
  /// sound, and the user can mute it in Android without touching the alarms.
  Future<AndroidNotificationDetails> _channel() async {
    return AndroidNotificationDetails(
      'insulink_weekly_summary',
      await _strings.get('alarm.channel.weekly_summary.name'),
      channelDescription: await _strings.get(
        'alarm.channel.weekly_summary.desc',
      ),
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      playSound: false,
      enableVibration: false,
    );
  }
}

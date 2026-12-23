import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:insulink/src/demo/demo_mode.dart';
import 'package:insulink/src/localization/service_strings.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_reminder.dart';
import 'package:insulink/src/medication/medication_schedule.dart';
import 'package:insulink/src/medication/medication_taken_inbox.dart';
import 'package:timezone/timezone.dart' as timezone;

/// Hands the coming reminders to Android's own scheduler, so they arrive with
/// the app closed and without a sensor service running (`docs/MEDICATION.md`).
///
/// ponytail: planned [_horizonDays] ahead and topped up on every app start and
/// resume. An app not opened for that long stops reminding; plan from the
/// service tick too if that ever matters.
class MedicationReminders {
  static const _horizonDays = 14;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final ServiceStrings _strings = ServiceStrings();

  /// Brings the scheduled reminders in line with [schedule]: plans what is
  /// missing, drops what no longer applies, leaves the rest alone. Never
  /// throws, a dose must stay noted even when Android refuses an alarm.
  Future<void> plan(MedicationSchedule schedule, DateTime now) async {
    if (DemoMode.enabled) {
      return;
    }
    try {
      await _replan({
        for (final reminder in upcoming(schedule, now)) reminder.id: reminder,
      });
    } catch (error) {
      debugPrint('medication reminders not planned: $error');
    }
  }

  /// The reminders still ahead within the horizon.
  List<MedicationReminder> upcoming(
    MedicationSchedule schedule,
    DateTime now,
  ) => [
    for (var offset = 0; offset < _horizonDays; offset++)
      ..._remindersOf(
        schedule.dosesOn(DateTime(now.year, now.month, now.day + offset)),
      ).where((reminder) => reminder.time.isAfter(now)),
  ];

  List<MedicationReminder> _remindersOf(List<MedicationDose> doses) {
    final byMinute = <int, List<MedicationDose>>{};
    for (final dose in doses) {
      if (dose.isOpen && dose.medication.remind) {
        byMinute.putIfAbsent(dose.minute, () => []).add(dose);
      }
    }
    return [for (final group in byMinute.values) MedicationReminder(group)];
  }

  Future<void> _replan(Map<int, MedicationReminder> wanted) async {
    final title = await _strings.get('medication.reminder.title');
    final path = MedicationTakenInbox.shared().path;
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (MedicationReminderPayload.parse(pending.payload) == null) {
        continue;
      }
      final reminder = wanted[pending.id];
      if (reminder != null &&
          pending.title == title &&
          pending.body == reminder.body &&
          pending.payload == reminder.payload(path)) {
        wanted.remove(pending.id);
      } else {
        await _plugin.cancel(id: pending.id);
      }
    }
    await _schedule(wanted.values, title, path);
  }

  Future<void> _schedule(
    Iterable<MedicationReminder> reminders,
    String title,
    String path,
  ) async {
    if (reminders.isEmpty) {
      return;
    }
    final details = NotificationDetails(android: await _channel());
    final mode = await _mode();
    for (final reminder in reminders) {
      await _plugin.zonedSchedule(
        id: reminder.id,
        title: title,
        body: reminder.body,
        payload: reminder.payload(path),
        scheduledDate: timezone.TZDateTime.from(reminder.time, timezone.UTC),
        notificationDetails: details,
        androidScheduleMode: mode,
      );
    }
  }

  /// Takes the reminder for [doses], all due at one minute, out of the shade.
  Future<void> withdraw(List<MedicationDose> doses) async {
    if (DemoMode.enabled) {
      return;
    }
    try {
      await _plugin.cancel(id: MedicationReminder(doses).id);
    } catch (error) {
      debugPrint('medication reminder not withdrawn: $error');
    }
  }

  /// On the minute where Android allows it, otherwise as close as it gets.
  Future<AndroidScheduleMode> _mode() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.canScheduleExactNotifications() ?? false
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Private on the lock screen: which medication someone takes is nobody
  /// else's business.
  Future<AndroidNotificationDetails> _channel() async {
    return AndroidNotificationDetails(
      'insulink_medication',
      await _strings.get('alarm.channel.medication.name'),
      channelDescription: await _strings.get('alarm.channel.medication.desc'),
      icon: 'notification',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.private,
      actions: [
        AndroidNotificationAction(
          MedicationReminder.takenAction,
          await _strings.get('medication.taken'),
        ),
      ],
    );
  }
}

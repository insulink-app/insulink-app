import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:insulink/src/medication/medication_reminder.dart';
import 'package:insulink/src/medication/medication_taken_inbox.dart';

/// A tap on a medication reminder: its "Taken" button is written to the inbox,
/// its body asks for the medication page.
///
/// UI-free for the reason `WeeklyStatsTap` is: `main.dart` opens the page once
/// there is a navigator.
class MedicationNotificationTap {
  const MedicationNotificationTap(this._response);

  /// True from the tap on the body until the page has been opened.
  static final ValueNotifier<bool> requested = ValueNotifier(false);

  final NotificationResponse _response;

  /// False when the notification was not a medication reminder.
  bool handle() {
    final payload = MedicationReminderPayload.parse(_response.payload);
    if (payload == null) {
      return false;
    }
    if (_response.actionId == MedicationReminder.takenAction) {
      MedicationTakenInbox(
        payload.inboxPath,
      ).record(payload.doseKeys, DateTime.now());
    } else {
      requested.value = true;
    }
    return true;
  }
}

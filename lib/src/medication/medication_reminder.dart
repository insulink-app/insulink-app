import 'dart:convert';

import 'package:insulink/src/medication/medication_dose.dart';

/// One reminder: every open dose due at the same minute, in one notification.
class MedicationReminder {
  const MedicationReminder(this.doses);

  final List<MedicationDose> doses;

  /// The button that notes all of [doses] as taken.
  static const takenAction = 'medication_taken';
  static const _idBase = 1 << 30;

  DateTime get time => doses.first.time;

  /// The wall-clock minute above every fixed notification id, so the reminder
  /// for a moment is found again without storing which id it got.
  int get id {
    final at = time;
    final wall = DateTime.utc(at.year, at.month, at.day, at.hour, at.minute);
    return _idBase +
        wall.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;
  }

  String get body => doses.map((dose) => dose.label).join(', ');

  /// The moment is part of it, so a reminder planned in another time zone no
  /// longer matches and is planned again.
  String payload(String inboxPath) => jsonEncode({
    'medication': [for (final dose in doses) dose.key],
    'at': time.millisecondsSinceEpoch,
    'inbox': inboxPath,
  });
}

/// A reminder's payload, read back. [parse] answers null for the payload of any
/// other notification.
class MedicationReminderPayload {
  const MedicationReminderPayload(this.doseKeys, this.inboxPath);

  final List<String> doseKeys;
  final String inboxPath;

  static MedicationReminderPayload? parse(String? payload) {
    if (payload == null || !payload.startsWith('{"medication":')) {
      return null;
    }
    final json = jsonDecode(payload) as Map<String, dynamic>;
    return MedicationReminderPayload(
      (json['medication'] as List).cast<String>(),
      json['inbox'] as String,
    );
  }
}

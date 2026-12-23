import 'package:insulink/src/medication/medication.dart';
import 'package:intl/intl.dart';

/// Where one planned dose stands. [due] is open and past its time.
enum DoseStatus { upcoming, due, taken, skipped }

/// What the user noted for one planned dose, and when.
class MedicationIntake {
  const MedicationIntake({required this.atMs, this.skipped = false});

  final int atMs;
  final bool skipped;

  DateTime get at => DateTime.fromMillisecondsSinceEpoch(atMs);

  Map<String, dynamic> toJson() => {'at': atMs, 'skipped': skipped};

  factory MedicationIntake.fromJson(Map<String, dynamic> json) =>
      MedicationIntake(
        atMs: json['at'] as int,
        skipped: json['skipped'] as bool,
      );
}

/// One planned dose on one day, with what was noted for it.
class MedicationDose {
  const MedicationDose({
    required this.medication,
    required this.phase,
    required this.day,
    required this.minute,
    this.intake,
  });

  final Medication medication;
  final MedicationPhase phase;

  /// Local midnight of its day.
  final DateTime day;
  final int minute;
  final MedicationIntake? intake;

  /// Built from the clock fields, so 08:00 stays 08:00 across a clock change.
  DateTime get time =>
      DateTime(day.year, day.month, day.day, minute ~/ 60, minute % 60);

  String get clock => phase.clock(minute);

  String get label => '${medication.name} ${phase.dose}';

  /// The intake log's key, stable however often the plan is edited.
  String get key =>
      '${medication.id}|${DateFormat('yyyy-MM-dd').format(day)}|$minute';

  bool get isOpen => intake == null;

  DoseStatus statusAt(DateTime now) {
    final noted = intake;
    if (noted != null) {
      return noted.skipped ? DoseStatus.skipped : DoseStatus.taken;
    }
    return time.isAfter(now) ? DoseStatus.upcoming : DoseStatus.due;
  }
}

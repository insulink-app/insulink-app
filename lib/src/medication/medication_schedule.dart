import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_dose.dart';

/// The planned doses of a day, worked out from the medications and the intake
/// log. Nothing is stored per planned dose: an edit of the plan is enough.
class MedicationSchedule {
  const MedicationSchedule(this.medications, this.log);

  final List<Medication> medications;
  final Map<String, MedicationIntake> log;

  /// A dose this shortly before the medication was entered still counts, so
  /// entering it over breakfast lets the breakfast dose be ticked.
  static const _entryGrace = Duration(hours: 2);

  /// How long yesterday's open dose stays due after its time, so the 23:00 one
  /// does not vanish at midnight.
  static const _overnight = Duration(hours: 4);

  /// [day]'s doses by time.
  List<MedicationDose> dosesOn(DateTime day) {
    final midnight = DateTime(day.year, day.month, day.day);
    return [
      for (final medication in medications) ..._planned(medication, midnight),
    ]..sort((one, other) => one.minute.compareTo(other.minute));
  }

  Iterable<MedicationDose> _planned(Medication medication, DateTime day) {
    final phase = medication.phaseOn(day);
    if (phase == null) {
      return const [];
    }
    return phase.minutes
        .map((minute) => _dose(medication, phase, day, minute))
        .where(_counts);
  }

  MedicationDose _dose(
    Medication medication,
    MedicationPhase phase,
    DateTime day,
    int minute,
  ) {
    final bare = MedicationDose(
      medication: medication,
      phase: phase,
      day: day,
      minute: minute,
    );
    return MedicationDose(
      medication: medication,
      phase: phase,
      day: day,
      minute: minute,
      intake: log[bare.key],
    );
  }

  /// A noted dose always counts; an open one only between entering and stopping
  /// the medication.
  bool _counts(MedicationDose dose) {
    if (!dose.isOpen) {
      return true;
    }
    final at = dose.time.millisecondsSinceEpoch;
    final from = dose.medication.addedAtMs - _entryGrace.inMilliseconds;
    final until = dose.medication.stoppedAtMs;
    return at >= from && (until == null || at < until);
  }

  /// Open doses whose time has come, oldest first.
  List<MedicationDose> dueAt(DateTime now) => [
    for (final dose in dosesOn(DateTime(now.year, now.month, now.day - 1)))
      if (dose.isOpen && now.difference(dose.time) < _overnight) dose,
    for (final dose in dosesOn(now))
      if (dose.statusAt(now) == DoseStatus.due) dose,
  ];

  /// The day an edited plan takes over. Today, unless a dose of [medication] is
  /// already noted today: moving 08:00 to 09:00 after the 08:00 dose would
  /// otherwise leave 09:00 open and ask for the same dose twice.
  DateTime changeAppliesFrom(Medication medication, DateTime now) {
    final notedToday = dosesOn(
      now,
    ).any((dose) => dose.medication.id == medication.id && !dose.isOpen);
    return DateTime(now.year, now.month, now.day + (notedToday ? 1 : 0));
  }
}

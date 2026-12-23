import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_reminders.dart';
import 'package:insulink/src/medication/medication_schedule.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const morning = 8 * 60;
  const evening = 20 * 60;
  final entered = DateTime(2026, 12, 23, 14);

  Medication medication({
    String id = 'one',
    List<int> minutes = const [morning, evening],
    DateTime? start,
    DateTime? addedAt,
  }) => Medication(
    id: id,
    name: 'Example',
    phases: [
      MedicationPhase(
        from: start ?? DateTime(2026, 12, 20),
        dose: '20 mg',
        minutes: minutes,
      ),
    ],
    addedAtMs: (addedAt ?? entered).millisecondsSinceEpoch,
  );

  MedicationIntake intakeAt(DateTime at) =>
      MedicationIntake(atMs: at.millisecondsSinceEpoch);

  Medication lowered(Medication from, DateTime effective) => from.edited(
    name: from.name,
    remind: true,
    start: from.start,
    dose: '10 mg',
    minutes: const [morning],
    effective: effective,
  );

  test('doses from before the app knew the medication are not open', () {
    final schedule = MedicationSchedule([medication()], const {});
    expect(schedule.dosesOn(DateTime(2026, 12, 22)), isEmpty);
    expect(schedule.dosesOn(entered).map((dose) => dose.minute), [evening]);
    expect(schedule.dosesOn(DateTime(2026, 12, 24)), hasLength(2));
  });

  test('a dose shortly before entering can still be ticked', () {
    final schedule = MedicationSchedule([
      medication(addedAt: DateTime(2026, 12, 23, 9)),
    ], const {});
    expect(schedule.dosesOn(entered), hasLength(2));
  });

  test('a changed dose leaves the days before it alone', () {
    final changed = lowered(medication(), DateTime(2026, 12, 25));
    expect(changed.phaseOn(DateTime(2026, 12, 24))!.dose, '20 mg');
    expect(changed.phaseOn(DateTime(2026, 12, 25))!.dose, '10 mg');
  });

  test('taking the change back leaves one phase', () {
    final original = medication();
    final day = DateTime(2026, 12, 25);
    final back = lowered(original, day).edited(
      name: original.name,
      remind: true,
      start: original.start,
      dose: '20 mg',
      minutes: const [morning, evening],
      effective: day,
    );
    expect(back.phases, hasLength(1));
  });

  test('a change waits for tomorrow once a dose is noted today', () {
    final plan = medication(addedAt: DateTime(2026, 12, 20));
    final open = MedicationSchedule([plan], const {});
    expect(open.changeAppliesFrom(plan, entered), DateTime(2026, 12, 23));
    final key = open.dosesOn(entered).first.key;
    final noted = MedicationSchedule([plan], {key: intakeAt(entered)});
    expect(noted.changeAppliesFrom(plan, entered), DateTime(2026, 12, 24));
  });

  test('stopping keeps what was taken and drops what was to come', () {
    final plan = medication(addedAt: DateTime(2026, 12, 20));
    final key = MedicationSchedule([plan], const {}).dosesOn(entered).first.key;
    final schedule = MedicationSchedule(
      [plan.stopped(entered)],
      {key: intakeAt(entered)},
    );
    expect(schedule.dosesOn(entered).map((dose) => dose.minute), [morning]);
    expect(schedule.dosesOn(DateTime(2026, 12, 24)), isEmpty);
  });

  test('a late dose stays due past midnight, but not all day', () {
    final schedule = MedicationSchedule([
      medication(minutes: const [23 * 60]),
    ], const {});
    expect(schedule.dueAt(DateTime(2026, 12, 24, 0, 30)), hasLength(1));
    expect(schedule.dueAt(DateTime(2026, 12, 24, 9)), isEmpty);
  });

  test('a dose keeps its clock time across the change to summer time', () {
    final schedule = MedicationSchedule([medication()], const {});
    expect(schedule.dosesOn(DateTime(2027, 3, 28)).first.time.hour, 8);
  });

  test('a medication survives its json form', () {
    final changed = lowered(
      medication(),
      DateTime(2026, 12, 25),
    ).stopped(entered);
    final read = Medication.fromJson(changed.toJson());
    expect(read.toJson(), changed.toJson());
    expect(read.start, DateTime(2026, 12, 20));
  });

  group('reminders', () {
    test('one per time for all medications, none for the past', () {
      final schedule = MedicationSchedule([
        medication(),
        medication(id: 'two', minutes: const [evening]),
      ], const {});
      final upcoming = MedicationReminders().upcoming(schedule, entered);
      expect(upcoming.first.time, DateTime(2026, 12, 23, 20));
      expect(upcoming.first.doses, hasLength(2));
      expect(upcoming.map((reminder) => reminder.id).toSet(), hasLength(27));
      expect(upcoming, hasLength(27));
    });

    test('a dose taken early is not reminded of', () {
      final plan = medication();
      final key = MedicationSchedule([
        plan,
      ], const {}).dosesOn(entered).single.key;
      final schedule = MedicationSchedule([plan], {key: intakeAt(entered)});
      expect(
        MedicationReminders().upcoming(schedule, entered).first.time,
        DateTime(2026, 12, 24, 8),
      );
    });
  });
}

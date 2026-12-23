import 'package:intl/intl.dart';

/// A dose and its times of day, valid from [from] until the next phase starts.
class MedicationPhase {
  const MedicationPhase({
    required this.from,
    required this.dose,
    required this.minutes,
  });

  /// Local midnight of the first day.
  final DateTime from;

  /// As the user wrote it ("10 mg", "1/2 Tablette"); never calculated with.
  final String dose;

  /// Minutes since midnight, ascending.
  final List<int> minutes;

  String get times => minutes.map(clock).join(', ');

  /// A minute of the day as "08:00".
  String clock(int minute) => DateFormat(
    'HH:mm',
  ).format(DateTime(2000, 1, 1, minute ~/ 60, minute % 60));

  bool samePlanAs(MedicationPhase other) =>
      dose == other.dose && times == other.times;

  MedicationPhase startingAt(DateTime day) =>
      MedicationPhase(from: day, dose: dose, minutes: minutes);

  Map<String, dynamic> toJson() => {
    'from': DateFormat('yyyy-MM-dd').format(from),
    'dose': dose,
    'minutes': minutes,
  };

  factory MedicationPhase.fromJson(Map<String, dynamic> json) =>
      MedicationPhase(
        from: DateTime.parse(json['from'] as String),
        dose: json['dose'] as String,
        minutes: (json['minutes'] as List).cast<int>(),
      );
}

/// One medication and how its dose went over time.
///
/// A changed dose opens a new [MedicationPhase] instead of rewriting the old
/// one, so past days keep showing what was taken then (`docs/MEDICATION.md`).
class Medication {
  const Medication({
    required this.id,
    required this.name,
    required this.phases,
    required this.addedAtMs,
    this.remind = true,
    this.stoppedAtMs,
  });

  final String id;
  final String name;

  /// Never empty, oldest first.
  final List<MedicationPhase> phases;

  /// When it was entered. The start may lie long before; doses from before the
  /// app knew about them are neither open nor missed.
  final int addedAtMs;
  final bool remind;
  final int? stoppedAtMs;

  DateTime get start => phases.first.from;

  bool get isStopped => stoppedAtMs != null;

  /// The phase in force on [day], or null before the start.
  MedicationPhase? phaseOn(DateTime day) =>
      phases.where((phase) => !phase.from.isAfter(day)).lastOrNull;

  /// The same medication after an edit. A new dose or new times apply from
  /// [effective] on (never before the start); a later phase not begun yet is
  /// replaced. [start] stays before the second phase, whose days are history.
  Medication edited({
    required String name,
    required bool remind,
    required DateTime start,
    required String dose,
    required List<int> minutes,
    required DateTime effective,
  }) {
    final moved = [phases.first.startingAt(start), ...phases.skip(1)];
    final from = effective.isBefore(start) ? start : effective;
    final wanted = MedicationPhase(from: from, dose: dose, minutes: minutes);
    return _copy(
      name: name,
      remind: remind,
      phases: moved.last.samePlanAs(wanted)
          ? moved
          : _withPhase(
              moved.where((phase) => phase.from.isBefore(from)),
              wanted,
            ),
    );
  }

  /// Going back to the dose before leaves one phase, not two equal ones.
  List<MedicationPhase> _withPhase(
    Iterable<MedicationPhase> kept,
    MedicationPhase added,
  ) => [...kept, if (kept.isEmpty || !kept.last.samePlanAs(added)) added];

  Medication stopped(DateTime at) =>
      _copy(stoppedAtMs: at.millisecondsSinceEpoch);

  Medication _copy({
    String? name,
    bool? remind,
    List<MedicationPhase>? phases,
    int? stoppedAtMs,
  }) => Medication(
    id: id,
    name: name ?? this.name,
    phases: phases ?? this.phases,
    addedAtMs: addedAtMs,
    remind: remind ?? this.remind,
    stoppedAtMs: stoppedAtMs ?? this.stoppedAtMs,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phases': [for (final phase in phases) phase.toJson()],
    'added_at': addedAtMs,
    'remind': remind,
    'stopped_at': ?stoppedAtMs,
  };

  factory Medication.fromJson(Map<String, dynamic> json) => Medication(
    id: json['id'] as String,
    name: json['name'] as String,
    phases: [
      for (final phase in json['phases'] as List)
        MedicationPhase.fromJson((phase as Map).cast()),
    ],
    addedAtMs: json['added_at'] as int,
    remind: json['remind'] as bool,
    stoppedAtMs: json['stopped_at'] as int?,
  );
}

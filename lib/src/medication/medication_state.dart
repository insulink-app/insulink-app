import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:insulink/src/demo/demo_mode.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_reminders.dart';
import 'package:insulink/src/medication/medication_schedule.dart';
import 'package:insulink/src/medication/medication_taken_inbox.dart';
import 'package:insulink/src/trash/trash_entry.dart';
import 'package:insulink/src/trash/trash_store.dart';

/// The user's medications and what was taken of them. Kept on this phone only,
/// the account has no place for them yet (`docs/MEDICATION.md`).
///
/// ponytail: the intake log is one value that grows by a line per dose. Bucket
/// it by month, like the glucose archive, if years of it ever make it slow.
class MedicationState extends ChangeNotifier {
  MedicationState({MedicationReminders? reminders, MedicationTakenInbox? inbox})
    : _reminders = reminders ?? MedicationReminders(),
      _injectedInbox = inbox;

  /// Everything of this feature in secure storage; survives a sign-out.
  static const storagePrefix = 'medication.';
  static const _plansKey = '${storagePrefix}plans';
  static const _logKey = '${storagePrefix}log';
  static const _storage = FlutterSecureStorage();

  final MedicationReminders _reminders;
  final MedicationTakenInbox? _injectedInbox;
  MedicationSchedule _schedule = const MedicationSchedule([], {});
  Future<void> _queue = Future.value();
  int _revision = 0;
  bool _loaded = false;

  MedicationSchedule get schedule => _schedule;

  List<Medication> get active => [
    for (final medication in _schedule.medications)
      if (!medication.isStopped) medication,
  ];

  List<Medication> get stopped => [
    for (final medication in _schedule.medications)
      if (medication.isStopped) medication,
  ];

  /// Reads the store again, books what was tapped in a reminder meanwhile and
  /// tops the reminders up. Runs on start and on every resume.
  ///
  /// A change made while the store is being read is newer than what was read, so
  /// the read is dropped then.
  Future<void> reload() => _inTurn(() async {
    final revision = _revision;
    final plans = await _storage.read(key: _plansKey);
    final log = await _storage.read(key: _logKey);
    if (revision == _revision) {
      _schedule = MedicationSchedule(_readPlans(plans), _readLog(log));
    }
    _loaded = true;
    await _bookInbox();
    notifyListeners();
    await _reminders.plan(_schedule, DateTime.now());
  });

  /// Adds [medication], or replaces the one with its id. Also the way back out
  /// of the trash: its log was kept, so its history returns with it.
  Future<void> save(Medication medication) => _change(
    medications: (all) {
      final index = all.indexWhere((known) => known.id == medication.id);
      if (index < 0) {
        return [...all, medication];
      }
      return [...all]..[index] = medication;
    },
  );

  Future<void> remove(Medication medication) async {
    await const TrashStore().keep(TrashKind.medication, medication.toJson());
    await _change(
      medications: (all) => [
        for (final known in all)
          if (known.id != medication.id) known,
      ],
    );
  }

  /// Forgets every medication with its log and cancels the reminders. Goes
  /// through the running state, or its next change would store them again.
  Future<void> wipe() => _change(medications: (_) => [], log: (_) => {});

  /// Notes the same [intake] for all [doses]; null opens them again.
  Future<void> note(List<MedicationDose> doses, MedicationIntake? intake) =>
      _change(
        log: (known) {
          final next = {...known};
          for (final dose in doses) {
            next.remove(dose.key);
            if (intake != null) {
              next[dose.key] = intake;
            }
          }
          return next;
        },
      );

  /// Shows a change at once; storing it and carrying it over to the reminders
  /// follow in turn, so ticking several doses never waits for Android. A change
  /// before the first read waits for it, or it would overwrite the stored plan.
  Future<void> _change({
    List<Medication> Function(List<Medication>)? medications,
    Map<String, MedicationIntake> Function(Map<String, MedicationIntake>)? log,
  }) async {
    if (!_loaded) {
      await reload();
    }
    final before = _schedule;
    _schedule = MedicationSchedule(
      medications?.call(before.medications) ?? before.medications,
      log?.call(before.log) ?? before.log,
    );
    _revision++;
    notifyListeners();
    await _inTurn(() async {
      final now = DateTime.now();
      await _persist();
      await _withdrawAnswered(before, now);
      await _reminders.plan(_schedule, now);
    });
  }

  Future<void> _inTurn(Future<void> Function() step) {
    final run = _queue.then((_) => step());
    _queue = run.catchError((Object _) {});
    return run;
  }

  /// Clears the reminders in the shade that have nothing open left: ticked off
  /// in the app, stopped or deleted. One that still has a dose open stays.
  Future<void> _withdrawAnswered(
    MedicationSchedule before,
    DateTime now,
  ) async {
    final open = {for (final dose in _schedule.dueAt(now)) dose.time};
    for (final dose in before.dueAt(now)) {
      if (!open.contains(dose.time)) {
        await _reminders.withdraw([dose]);
      }
    }
  }

  /// A dose already answered in the app keeps that answer.
  Future<void> _bookInbox() async {
    if (DemoMode.enabled) {
      return;
    }
    final inbox = _injectedInbox ?? MedicationTakenInbox.shared();
    final tapped = inbox.read();
    if (tapped.isEmpty) {
      return;
    }
    _schedule = MedicationSchedule(_schedule.medications, {
      for (final entry in tapped.entries)
        entry.key: MedicationIntake(atMs: entry.value),
      ..._schedule.log,
    });
    await _persist();
    inbox.clear();
  }

  Future<void> _persist() async {
    await _storage.write(
      key: _plansKey,
      value: jsonEncode([
        for (final medication in _schedule.medications) medication.toJson(),
      ]),
    );
    await _storage.write(
      key: _logKey,
      value: jsonEncode({
        for (final entry in _schedule.log.entries)
          entry.key: entry.value.toJson(),
      }),
    );
  }

  List<Medication> _readPlans(String? raw) => [
    if (raw != null)
      for (final json in jsonDecode(raw) as List)
        Medication.fromJson((json as Map).cast()),
  ];

  Map<String, MedicationIntake> _readLog(String? raw) => {
    if (raw != null)
      for (final entry in (jsonDecode(raw) as Map<String, dynamic>).entries)
        entry.key: MedicationIntake.fromJson((entry.value as Map).cast()),
  };
}

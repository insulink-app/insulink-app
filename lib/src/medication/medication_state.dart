import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:insulink/src/demo/demo_mode.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_reminders.dart';
import 'package:insulink/src/medication/medication_schedule.dart';
import 'package:insulink/src/medication/medication_store.dart';
import 'package:insulink/src/medication/medication_sync.dart';
import 'package:insulink/src/medication/medication_taken_inbox.dart';
import 'package:insulink/src/trash/trash_entry.dart';
import 'package:insulink/src/trash/trash_store.dart';

/// The user's medications and what was taken of them, kept in the
/// [MedicationStore] and mirrored to the account by [MedicationSync]
/// (`docs/MEDICATION.md`).
class MedicationState extends ChangeNotifier {
  MedicationState({MedicationReminders? reminders, MedicationTakenInbox? inbox})
    : _reminders = reminders ?? MedicationReminders(),
      _injectedInbox = inbox;

  static const _store = MedicationStore();
  static const _sync = MedicationSync();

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
    final stored = await _store.load();
    if (revision == _revision) {
      _schedule = stored;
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

  /// Forgets every medication with its log on this phone and cancels the
  /// reminders, on sign-out and once the account is deleted. Goes through the
  /// running state, or its next change would store them again. The account's
  /// copy stays as it is: nothing of this is pushed.
  Future<void> wipe() {
    _sync.cancel();
    return _change(medications: (_) => [], log: (_) => {}, mirror: false);
  }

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

  /// Shows a change at once; storing it, queueing it for the account ([mirror])
  /// and carrying it over to the reminders follow in turn, so ticking several
  /// doses never waits for Android. A change before the first read waits for
  /// it, or it would overwrite the stored plan.
  Future<void> _change({
    List<Medication> Function(List<Medication>)? medications,
    Map<String, MedicationIntake> Function(Map<String, MedicationIntake>)? log,
    bool mirror = true,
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
      await _store.save(_schedule);
      if (mirror) {
        await _sync.push();
      }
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
    await _store.save(_schedule);
    await _sync.push();
    inbox.clear();
  }
}

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_schedule.dart';
import 'package:insulink/src/medication/medication_store.dart';
import 'package:insulink/src/request/request.dart';
import 'package:insulink/src/request/response_json.dart';
import 'package:insulink/src/request/sync_ledger.dart';

/// Mirrors the medications and their intake log to the account (`/medication/…`)
/// and pulls them back on sign-in and cold start. Same shape as `InventorySync`:
/// [push] debounces a replace-all POST of both, [pull] writes the account's copy
/// into the [MedicationStore] before `MedicationState` reads it again.
///
/// Nothing is sent before the first pull has succeeded. Until then this phone
/// may hold only part of what the account has (a fresh install whose pull
/// failed), or medications from before they were synced that the account lacks,
/// and a replace-all push of a partial copy would delete the rest. That first
/// pull therefore merges and pushes the union (`docs/MEDICATION.md`).
class MedicationSync {
  const MedicationSync();

  static const _store = MedicationStore();
  static const _ledger = SyncLedger();
  static const _storage = FlutterSecureStorage();
  static const _ledgerKey = 'medication';
  static const _adoptedKey = '${MedicationStore.storagePrefix}adopted';
  static Timer? _timer;

  /// Queues a replace-all push of the store (debounced 3 s). The [SyncLedger]
  /// mark stays until the account accepts it, so a failed push is merged on
  /// the next pull instead of reverted.
  Future<void> push() async {
    await _ledger.mark(_ledgerKey);
    if (!await _adopted()) {
      return;
    }
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 3), _sendMarked);
  }

  /// Drops a queued push. On sign-out, so the emptied store is not sent.
  void cancel() => _timer?.cancel();

  /// A change made while this push was on its way armed a newer timer and is
  /// not in it, so the mark stays for that one.
  Future<void> _sendMarked() async {
    final sending = _timer;
    if (await _send() && identical(sending, _timer)) {
      await _ledger.clear(_ledgerKey);
    }
  }

  Future<bool> _send() async {
    final schedule = await _store.load();
    final response = await Request.post(
      url: '/medication/sync/',
      body: {
        'medications': [
          for (final medication in schedule.medications) medication.toJson(),
        ],
        'intakes': [
          for (final entry in schedule.log.entries)
            _row(entry.key, entry.value),
        ],
      },
    ).send(null);
    return response.isApiSuccess;
  }

  /// Adopts the account's copy into the store. While a local change is
  /// unconfirmed, or nothing was ever adopted, both copies are merged (the
  /// local one wins) and the union is pushed.
  Future<void> pull(BuildContext? context) async {
    final response = await Request.get(
      url: '/medication/find/',
    ).send(context);
    final body = response.jsonObject;
    if (body == null || body['success'] != true) {
      return;
    }
    if (body['medications'] is! List || body['intakes'] is! List) {
      return;
    }
    final account = _schedule(body);
    final pending = !await _adopted() || await _ledger.isDirty(_ledgerKey);
    await _store.save(
      pending ? _merged(await _store.load(), account) : account,
    );
    await _storage.write(key: _adoptedKey, value: 'true');
    if (pending) {
      await push();
    }
  }

  Future<bool> _adopted() async =>
      await _storage.read(key: _adoptedKey) == 'true';

  /// ponytail: keeps what either side has, so a medication deleted or a dose
  /// reopened while unconfirmed comes back once, as with every [SyncLedger]
  /// merge. Tombstones if that ever matters.
  MedicationSchedule _merged(
    MedicationSchedule local,
    MedicationSchedule account,
  ) => MedicationSchedule(
    _ledger.merge(
      local.medications,
      account.medications,
      (medication) => medication.id,
    ),
    {...account.log, ...local.log},
  );

  MedicationSchedule _schedule(Map<String, dynamic> body) => MedicationSchedule(
    [
      for (final plan in body['medications'] as List)
        Medication.fromJson((plan as Map).cast()),
    ],
    {
      for (final row in (body['intakes'] as List).cast<Map>())
        '${row['medication_id']}|${row['day']}|${row['minute']}':
            MedicationIntake.fromJson(row.cast()),
    },
  );

  /// The account names a dose by its parts; the log's key
  /// ([MedicationDose.key]) joins the same three.
  Map<String, dynamic> _row(String key, MedicationIntake intake) {
    final [medicationId, day, minute] = key.split('|');
    return {
      'medication_id': medicationId,
      'day': day,
      'minute': int.parse(minute),
      ...intake.toJson(),
    };
  }
}

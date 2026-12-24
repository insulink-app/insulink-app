import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_schedule.dart';

/// The medications and their intake log in secure storage on this phone
/// (`medication.plans`, `medication.log`), read and written whole.
///
/// ponytail: the intake log is one value that grows by a line per dose. Bucket
/// it by month, like the glucose archive, if years of it ever make it slow.
class MedicationStore {
  const MedicationStore();

  /// Everything of this feature in secure storage.
  static const storagePrefix = 'medication.';
  static const _plansKey = '${storagePrefix}plans';
  static const _logKey = '${storagePrefix}log';
  static const _storage = FlutterSecureStorage();

  Future<MedicationSchedule> load() async => MedicationSchedule(
    _readPlans(await _storage.read(key: _plansKey)),
    _readLog(await _storage.read(key: _logKey)),
  );

  Future<void> save(MedicationSchedule schedule) async {
    await _storage.write(
      key: _plansKey,
      value: jsonEncode([
        for (final medication in schedule.medications) medication.toJson(),
      ]),
    );
    await _storage.write(
      key: _logKey,
      value: jsonEncode({
        for (final entry in schedule.log.entries)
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

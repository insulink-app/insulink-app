import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'calibration_record.dart';

/// The one calibration slot both isolates share. One slot, not a list: a new
/// entry replaces whatever stood there, and the sensor itself keeps the last
/// calibration it took (`0x32`). Read straight from storage on every call, not
/// through `CgmStore`'s per-isolate cache, so each side sees the other's write.
class CalibrationStore {
  const CalibrationStore();

  static const _key = 'g7.calibration';

  FlutterSecureStorage get _storage => const FlutterSecureStorage();

  Future<CalibrationRecord?> load() async =>
      CalibrationRecord.decode(await _storage.read(key: _key));

  Future<void> save(CalibrationRecord record) =>
      _storage.write(key: _key, value: record.encode());

  /// Writes [record] only while the slot still holds the same entry, so an
  /// outcome from the service never overwrites a newer one from the user.
  Future<void> update(CalibrationRecord record) async {
    final current = await load();
    if (current != null && current.sameEntry(record)) {
      await save(record);
    }
  }

  Future<void> clear() => _storage.delete(key: _key);
}

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/calibration/calibration_record.dart';
import 'package:insulink/src/cgm/protocol/calibration.dart';
import 'package:insulink/src/cgm/protocol/device_info.dart';
import 'package:insulink/src/sensor/calibration/calibration_progress.dart';

void main() {
  final takenAt = DateTime(2026, 3, 4, 10);
  final entry = CalibrationRecord(
    sensorKey: 'AA:BB',
    glucoseMgdl: 120,
    takenAt: takenAt,
  );
  final accepted = entry
      .sent(5000)
      .answered(const G7CalibrateReply(result: 0, detail: 0));

  CalibrationPhase phaseOf(
    CalibrationRecord record, {
    G7DeviceInfo? info,
    Duration later = const Duration(minutes: 1),
  }) => CalibrationProgress(
    record: record,
    info: info ?? G7DeviceInfo(),
    now: takenAt.add(later),
  ).phase;

  G7DeviceInfo held({required int processing, int bg = 120, int at = 5000}) =>
      G7DeviceInfo()
        ..lastCalBgValue = bg
        ..lastCalTimeSec = at
        ..calProcessingStatus = processing;

  test('a waiting entry turns expired on screen after five minutes', () {
    expect(phaseOf(entry), CalibrationPhase.waiting);
    expect(
      phaseOf(entry, later: const Duration(minutes: 6)),
      CalibrationPhase.expired,
    );
  });

  test('accepted, then processing, then done once the sensor holds it', () {
    expect(phaseOf(accepted), CalibrationPhase.accepted);
    expect(
      phaseOf(accepted, info: held(processing: 2)),
      CalibrationPhase.processing,
    );
    expect(phaseOf(accepted, info: held(processing: 3)), CalibrationPhase.done);
  });

  test('an earlier calibration still reported is not this one', () {
    expect(
      phaseOf(accepted, info: held(processing: 3, bg: 98)),
      CalibrationPhase.accepted,
    );
    expect(
      phaseOf(accepted, info: held(processing: 3, at: 1000)),
      CalibrationPhase.accepted,
    );
  });

  test('a rejection is finished', () {
    final rejected = entry.refused(G7CalibrationRefusal.notPermitted);
    final progress = CalibrationProgress(
      record: rejected,
      info: G7DeviceInfo(),
      now: takenAt,
    );
    expect(progress.phase, CalibrationPhase.rejected);
    expect(progress.finished, isTrue);
  });
}

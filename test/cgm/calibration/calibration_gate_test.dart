import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/calibration/calibration_gate.dart';
import 'package:insulink/src/cgm/calibration/calibration_record.dart';
import 'package:insulink/src/cgm/protocol/calibration.dart';
import 'package:insulink/src/cgm/protocol/device_info.dart';

void main() {
  final receivedAt = DateTime(2026, 3, 4, 10, 0);
  const sensorNow = 200000;

  G7DeviceInfo bounds({bool permitted = true, int processing = 1}) =>
      G7DeviceInfo()
        ..calibrationsPermitted = permitted
        ..calProcessingStatus = processing;

  CalibrationGate gateFor({
    Duration ago = const Duration(minutes: 2),
    G7DeviceInfo? info,
    int attempts = 0,
    int sensorNowSec = sensorNow,
  }) => CalibrationGate(
    record: CalibrationRecord(
      sensorKey: 'AA:BB',
      glucoseMgdl: 120,
      takenAt: receivedAt.subtract(ago),
      attempts: attempts,
    ),
    info: info ?? bounds(),
    sensorNowSec: sensorNowSec,
    receivedAt: receivedAt,
  );

  test('the fingerstick time is put on the sensor clock', () {
    expect(gateFor().sensorAgeSec, sensorNow - 120);
    expect(gateFor().verdict, CalibrationVerdict.send);
  });

  test('older than five minutes is dropped', () {
    final gate = gateFor(ago: const Duration(minutes: 5, seconds: 1));
    expect(gate.verdict, CalibrationVerdict.expire);
  });

  test('a sensor that takes no calibration refuses it without a send', () {
    final gate = gateFor(info: bounds(permitted: false));
    expect(gate.verdict, CalibrationVerdict.refuse);
    expect(gate.refusal, G7CalibrationRefusal.notPermitted);
  });

  test('a time in the future or before the session is refused', () {
    final future = gateFor(ago: const Duration(seconds: -30));
    expect(future.refusal, G7CalibrationRefusal.timestampInFuture);
    final early = gateFor(sensorNowSec: 60);
    expect(early.refusal, G7CalibrationRefusal.earlierThanSessionStart);
  });

  test('it waits for the bounds, for processing, and after two attempts', () {
    expect(gateFor(info: G7DeviceInfo()).verdict, CalibrationVerdict.wait);
    expect(
      gateFor(info: bounds(processing: 2)).verdict,
      CalibrationVerdict.wait,
    );
    expect(gateFor(attempts: 2).verdict, CalibrationVerdict.wait);
  });
}

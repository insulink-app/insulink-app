import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/calibration/calibration_record.dart';
import 'package:insulink/src/cgm/calibration/calibration_sender.dart';
import 'package:insulink/src/cgm/calibration/calibration_store.dart';
import 'package:insulink/src/cgm/protocol/calibration.dart';
import 'package:insulink/src/cgm/protocol/device_info.dart';

void main() {
  const store = CalibrationStore();
  const sensorKey = 'AA:BB';
  late List<List<int>> written;
  late int changes;
  late G7CalibrationSender sender;
  final info = G7DeviceInfo()
    ..calibrationsPermitted = true
    ..calProcessingStatus = 1;

  Future<void> write(List<int> frame) async => written.add(frame);

  Future<void> offer(DateTime receivedAt) => sender.offer(
    write: write,
    info: info,
    sensorNowSec: 100000,
    receivedAt: receivedAt,
  );

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    written = [];
    changes = 0;
    sender = G7CalibrationSender(log: (_) {}, onChanged: () => changes++);
  });

  Future<DateTime> leaveWaiting({String key = sensorKey}) async {
    final takenAt = DateTime.now().subtract(const Duration(minutes: 1));
    await store.save(
      CalibrationRecord(sensorKey: key, glucoseMgdl: 120, takenAt: takenAt),
    );
    return takenAt;
  }

  test('sends once per connect and records the reply', () async {
    await leaveWaiting();
    sender.prepare(sensorKey);
    final now = DateTime.now();
    await Future.wait([offer(now), offer(now)]);
    await offer(now);
    expect(written, hasLength(1));
    expect(written.single.first, G7CalibrateRequest.opcode);
    expect((await store.load())!.attempts, 1);

    expect(
      sender.handleReply(Uint8List.fromList([0x34, 0, 0, 0]), write),
      isTrue,
    );
    await pumpEventQueue();
    final record = (await store.load())!;
    expect(record.stage, CalibrationStage.accepted);
    expect(written.last, [0x32]);
    expect(changes, 1);
  });

  test('a rejection keeps its reason', () async {
    await leaveWaiting();
    sender.prepare(sensorKey);
    await offer(DateTime.now());
    sender.handleReply(Uint8List.fromList([0x34, 0, 2, 10]), write);
    await pumpEventQueue();
    final record = (await store.load())!;
    expect(record.stage, CalibrationStage.rejected);
    expect(record.refusal, G7CalibrationRefusal.extremeOutlier);
  });

  test('a stale entry is dropped without a write', () async {
    final takenAt = await leaveWaiting();
    sender.prepare(sensorKey);
    await offer(takenAt.add(const Duration(minutes: 6)));
    expect(written, isEmpty);
    expect((await store.load())!.stage, CalibrationStage.expired);
  });

  test('another sensor\'s entry is left alone', () async {
    await leaveWaiting(key: 'CC:DD');
    sender.prepare(sensorKey);
    await offer(DateTime.now());
    expect(written, isEmpty);
    expect((await store.load())!.waiting, isTrue);
  });

  test('a duplicate on the retry means the first send arrived', () {
    final retried = CalibrationRecord(
      sensorKey: sensorKey,
      glucoseMgdl: 120,
      takenAt: DateTime(2026, 3, 4),
    ).sent(500).sent(501);
    const duplicate = G7CalibrateReply(result: 2, detail: 3);
    expect(retried.answered(duplicate).stage, CalibrationStage.accepted);
  });

  test('an outcome never overwrites a newer entry', () async {
    await leaveWaiting();
    sender.prepare(sensorKey);
    await offer(DateTime.now());
    await store.save(
      CalibrationRecord(
        sensorKey: sensorKey,
        glucoseMgdl: 95,
        takenAt: DateTime.now(),
      ),
    );
    sender.handleReply(Uint8List.fromList([0x34, 0, 0, 0]), write);
    await pumpEventQueue();
    final record = (await store.load())!;
    expect(record.glucoseMgdl, 95);
    expect(record.waiting, isTrue);
  });

  test('the record survives storage', () {
    final record = CalibrationRecord(
      sensorKey: sensorKey,
      glucoseMgdl: 140,
      takenAt: DateTime(2026, 3, 4, 9),
    ).sent(1234).answered(const G7CalibrateReply(result: 2, detail: 1));
    final restored = CalibrationRecord.decode(record.encode())!;
    expect(restored.encode(), record.encode());
    expect(restored.refusal, G7CalibrationRefusal.outsideRange);
    expect(CalibrationRecord.decode('not json'), isNull);
  });
}

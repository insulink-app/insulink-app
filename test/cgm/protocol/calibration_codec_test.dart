import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/protocol/calibration.dart';
import 'package:insulink/src/cgm/protocol/calibration_bounds.dart';

String hexOf(Uint8List frame) =>
    frame.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

Uint8List frameOf(String hex) => Uint8List.fromList([
  for (var index = 0; index < hex.length; index += 2)
    int.parse(hex.substring(index, index + 2), radix: 16),
]);

void main() {
  group('G7CalibrateRequest', () {
    test('G7SensorKit vector: 120 mg/dL at sensor age 0x00010203', () {
      const request = G7CalibrateRequest(
        glucoseMgdl: 120,
        sensorAgeSec: 0x00010203,
      );
      expect(hexOf(request.bytes), '34780003020100');
    });

    test('AndroidAPS vector: 145 mg/dL at 901259 s', () {
      const request = G7CalibrateRequest(
        glucoseMgdl: 145,
        sensorAgeSec: 901259,
      );
      expect(hexOf(request.bytes), '3491008bc00d00');
    });
  });

  group('G7CalibrateReply', () {
    test('accepted with high and with low confidence', () {
      final high = G7CalibrateReply.parse(frameOf('34000000'))!;
      final low = G7CalibrateReply.parse(frameOf('34000100'))!;
      expect(high.accepted, isTrue);
      expect(high.lowConfidence, isFalse);
      expect(low.accepted, isTrue);
      expect(low.lowConfidence, isTrue);
      expect(low.refusal, isNull);
    });

    test('an acceptance with a detail is an acceptance error', () {
      final reply = G7CalibrateReply.parse(frameOf('34000101'))!;
      expect(reply.accepted, isFalse);
      expect(reply.refusal, G7CalibrationRefusal.acceptanceError);
    });

    test('rejection details map to their reasons', () {
      G7CalibrationRefusal? refusalOf(String hex) =>
          G7CalibrateReply.parse(frameOf(hex))!.refusal;
      expect(refusalOf('34000200'), G7CalibrationRefusal.unspecified);
      expect(refusalOf('34000208'), G7CalibrationRefusal.notPermitted);
      expect(refusalOf('3400020a'), G7CalibrationRefusal.extremeOutlier);
      expect(refusalOf('3400020b'), G7CalibrationRefusal.stale);
      expect(refusalOf('3400020c'), G7CalibrationRefusal.unknown);
      expect(refusalOf('34000300'), G7CalibrationRefusal.factoryCalibrated);
      expect(refusalOf('34000500'), G7CalibrationRefusal.unknown);
    });

    test('anything but a 4-byte 0x34 frame is not a reply', () {
      expect(G7CalibrateReply.parse(frameOf('3400')), isNull);
      expect(G7CalibrateReply.parse(frameOf('4e000100')), isNull);
    });

    test('a refusal survives its persisted name', () {
      for (final refusal in G7CalibrationRefusal.values) {
        expect(G7CalibrationRefusal.fromWireName(refusal.wireName), refusal);
      }
      expect(G7CalibrationRefusal.fromWireName(null), isNull);
    });
  });

  group('0x32 byte meanings', () {
    test('processing bytes', () {
      expect(G7CalibrationProcessing.fromByte(0), G7CalibrationProcessing.none);
      expect(
        G7CalibrationProcessing.fromByte(2),
        G7CalibrationProcessing.inProgress,
      );
      expect(G7CalibrationProcessing.fromByte(4).complete, isTrue);
      expect(
        G7CalibrationProcessing.fromByte(9),
        G7CalibrationProcessing.unknown,
      );
      expect(
        G7CalibrationProcessing.fromByte(null),
        G7CalibrationProcessing.unknown,
      );
    });

    test('display bytes', () {
      expect(G7CalibrationDisplay.fromByte(2), G7CalibrationDisplay.phone);
      expect(G7CalibrationDisplay.fromByte(4), G7CalibrationDisplay.receiver);
      expect(
        G7CalibrationDisplay.fromByte(9),
        G7CalibrationDisplay.transmitter,
      );
      expect(G7CalibrationDisplay.fromByte(10), G7CalibrationDisplay.unknown);
    });
  });
}

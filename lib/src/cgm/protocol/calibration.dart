import 'dart:typed_data';

// The Dexcom G7 calibrate command (control `…3534`, opcode `0x34`) and its
// reply. `docs/PROTOCOL.md` "Calibration" has the frame, the sources and the
// reply table; `docs/CALIBRATION.md` the flow around it.
//
// Ported from LoopKit G7SensorKit, branch `dev`,
// `G7SensorKit/Messages/G7CalibrationMessage.swift` (MIT, Copyright (c) LoopKit
// Authors, `NOTICE`), whose reply meanings come from xDrip4iOS
// (`DexcomG7CalibrationMessages.swift`).

/// The 7-byte request: `34 ‖ glucose mg/dL u16 LE ‖ fingerstick time u32 LE`,
/// the time in seconds since sensor activation (the EGV's clock). No CRC and no
/// session fields: a G7 ONE+ refused the 9-byte G6 form with the CRC16 tail.
class G7CalibrateRequest {
  const G7CalibrateRequest({
    required this.glucoseMgdl,
    required this.sensorAgeSec,
  });

  static const opcode = 0x34;

  /// The range the sensor takes a meter value in.
  static const minMgdl = 40;
  static const maxMgdl = 400;

  final int glucoseMgdl;
  final int sensorAgeSec;

  /// The frame as written to the control characteristic.
  Uint8List get bytes {
    final frame = ByteData(7)
      ..setUint8(0, opcode)
      ..setUint16(1, glucoseMgdl, Endian.little)
      ..setUint32(3, sensorAgeSec, Endian.little);
    return frame.buffer.asUint8List();
  }
}

/// Why the sensor did not take a calibration, or why the app did not send it.
/// [wireName] is the persisted name and the locale key's last part.
enum G7CalibrationRefusal {
  factoryCalibrated('factory_calibrated'),
  acceptanceError('acceptance_error'),
  unspecified('unspecified'),
  outsideRange('outside_range'),
  timestampInFuture('timestamp_in_future'),
  duplicate('duplicate'),
  earlierThanSessionStart('earlier_than_session_start'),
  notInOrder('not_in_order'),
  alreadyEntered('already_entered'),
  disabled('disabled'),
  notPermitted('not_permitted'),
  boundsFailed('bounds_failed'),
  extremeOutlier('extreme_outlier'),
  stale('stale'),
  unknown('unknown');

  const G7CalibrationRefusal(this.wireName);

  final String wireName;

  /// The rejection reasons in the order of the reply's detail byte (0..11).
  static const byDetail = [
    unspecified,
    outsideRange,
    timestampInFuture,
    duplicate,
    earlierThanSessionStart,
    notInOrder,
    alreadyEntered,
    disabled,
    notPermitted,
    boundsFailed,
    extremeOutlier,
    stale,
  ];

  String get localeKey => 'sensor.calibration.refusal.$wireName';

  /// The refusal persisted as [name], or null for none.
  static G7CalibrationRefusal? fromWireName(String? name) {
    for (final refusal in values) {
      if (refusal.wireName == name) {
        return refusal;
      }
    }
    return null;
  }
}

/// The sensor's 4-byte answer: `34 ‖ txResponse ‖ result ‖ detail`. Result 0 is
/// accepted with high confidence, 1 with low, 2 rejected (reason in detail),
/// 3 factory calibrated. An acceptance only counts with detail 0.
class G7CalibrateReply {
  const G7CalibrateReply({required this.result, required this.detail});

  /// The reply in [frame], or null when it is not a calibrate reply.
  static G7CalibrateReply? parse(Uint8List frame) {
    if (frame.length < 4 || frame[0] != G7CalibrateRequest.opcode) {
      return null;
    }
    return G7CalibrateReply(result: frame[2], detail: frame[3]);
  }

  final int result;
  final int detail;

  bool get accepted => result <= 1 && detail == 0;

  bool get lowConfidence => result == 1;

  /// Null for an acceptance.
  G7CalibrationRefusal? get refusal {
    if (accepted) {
      return null;
    }
    return switch (result) {
      0 || 1 => G7CalibrationRefusal.acceptanceError,
      2 => _rejection,
      3 => G7CalibrationRefusal.factoryCalibrated,
      _ => G7CalibrationRefusal.unknown,
    };
  }

  G7CalibrationRefusal get _rejection =>
      detail < G7CalibrationRefusal.byDetail.length
      ? G7CalibrationRefusal.byDetail[detail]
      : G7CalibrationRefusal.unknown;
}

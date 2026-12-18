// The meaning of the calibration bytes in the `0x32` calibrationBounds reply
// (byte 13 processing, byte 15 display), from LoopKit G7SensorKit `dev`
// (`G7CalibrationMessage.swift`, MIT) and xDrip4iOS
// (`DexcomG7CalibrationMessages.swift`).

/// What the sensor is doing with its calibration. An accepted value reads
/// [inProgress] for about ten minutes, then [completeHigh] or [completeLow].
enum G7CalibrationProcessing {
  none(0, 'none'),
  factoryCalibrated(1, 'factory_calibrated'),
  inProgress(2, 'in_progress'),
  completeHigh(3, 'complete_high'),
  completeLow(4, 'complete_low'),
  unknown(-1, 'unknown');

  const G7CalibrationProcessing(this.code, this.wireName);

  final int code;
  final String wireName;

  static G7CalibrationProcessing fromByte(int? byte) {
    for (final processing in values) {
      if (processing.code == byte) {
        return processing;
      }
    }
    return unknown;
  }

  bool get complete => this == completeHigh || this == completeLow;

  String get localeKey => 'sensor.calibration.processing.$wireName';
}

/// Which kind of display entered the last calibration the sensor holds.
enum G7CalibrationDisplay {
  unknown,
  medical,
  phone,
  watch,
  receiver,
  pump,
  reader,
  tool,
  other,
  transmitter;

  /// The byte is the index; anything past the table is [unknown].
  static G7CalibrationDisplay fromByte(int? byte) {
    if (byte == null || byte < 0 || byte >= values.length) {
      return unknown;
    }
    return values[byte];
  }

  String get localeKey => 'sensor.calibration.display.$name';
}

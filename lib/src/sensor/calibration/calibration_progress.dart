import 'package:insulink/src/cgm/calibration/calibration_record.dart';
import 'package:insulink/src/cgm/protocol/calibration_bounds.dart';
import 'package:insulink/src/cgm/protocol/device_info.dart';

/// What the sensor page says about a calibration: waiting for the sensor's
/// next connect, accepted, being processed, done, rejected, or dropped unsent.
enum CalibrationPhase { waiting, accepted, processing, done, rejected, expired }

/// Reads the phase out of the stored entry and the sensor's latest `0x32`
/// state. The entry says how far the app got; the sensor state says what it
/// made of an accepted value (about ten minutes in progress, then complete).
class CalibrationProgress {
  const CalibrationProgress({
    required this.record,
    required this.info,
    required this.now,
  });

  final CalibrationRecord record;
  final G7DeviceInfo info;
  final DateTime now;

  /// How far the sensor's stored calibration time may sit from the one sent.
  static const _timeTolerance = 60;

  CalibrationPhase get phase => switch (record.stage) {
    CalibrationStage.waiting =>
      record.isStale(now) ? CalibrationPhase.expired : CalibrationPhase.waiting,
    CalibrationStage.accepted => _acceptedPhase,
    CalibrationStage.rejected => CalibrationPhase.rejected,
    CalibrationStage.expired => CalibrationPhase.expired,
  };

  /// Nothing more will happen to the entry.
  bool get finished =>
      phase != CalibrationPhase.waiting &&
      phase != CalibrationPhase.accepted &&
      phase != CalibrationPhase.processing;

  String get labelKey => 'sensor.calibration.phase.${phase.name}';

  CalibrationPhase get _acceptedPhase {
    final processing = info.calibrationProcessing;
    if (processing == G7CalibrationProcessing.inProgress) {
      return CalibrationPhase.processing;
    }
    return processing.complete && _heldBySensor
        ? CalibrationPhase.done
        : CalibrationPhase.accepted;
  }

  /// The sensor's last calibration is this entry, not an earlier one it still
  /// reports for a moment after accepting.
  bool get _heldBySensor {
    final sentAge = record.sensorAgeSec;
    final heldAge = info.lastCalTimeSec;
    if (info.lastCalBgValue != record.glucoseMgdl || heldAge == null) {
      return false;
    }
    return sentAge == null || (heldAge - sentAge).abs() <= _timeTolerance;
  }
}

import '../protocol/calibration.dart';
import '../protocol/calibration_bounds.dart';
import '../protocol/device_info.dart';
import 'calibration_record.dart';

/// What to do with a waiting calibration on this connect.
enum CalibrationVerdict { send, wait, expire, refuse }

/// Decides, on a G7 connect that has just delivered its glucose reply, whether
/// a waiting calibration goes out now. Pure, so the rules are testable without
/// a sensor (`docs/CALIBRATION.md`, "When it is sent").
class CalibrationGate {
  const CalibrationGate({
    required this.record,
    required this.info,
    required this.sensorNowSec,
    required this.receivedAt,
  });

  final CalibrationRecord record;
  final G7DeviceInfo info;

  /// The EGV's message time: the sensor clock at [receivedAt].
  final int sensorNowSec;
  final DateTime receivedAt;

  /// The fingerstick time on the sensor clock: seconds since activation.
  int get sensorAgeSec =>
      sensorNowSec - receivedAt.difference(record.takenAt).inSeconds;

  CalibrationVerdict get verdict {
    if (record.isStale(receivedAt)) {
      return CalibrationVerdict.expire;
    }
    if (refusal != null) {
      return CalibrationVerdict.refuse;
    }
    return _ready ? CalibrationVerdict.send : CalibrationVerdict.wait;
  }

  /// Why the app will not send it, before asking the sensor; null when nothing
  /// speaks against it.
  G7CalibrationRefusal? get refusal {
    if (info.calibrationsPermitted == false) {
      return G7CalibrationRefusal.notPermitted;
    }
    if (sensorAgeSec > sensorNowSec) {
      return G7CalibrationRefusal.timestampInFuture;
    }
    if (sensorAgeSec < 0) {
      return G7CalibrationRefusal.earlierThanSessionStart;
    }
    return null;
  }

  /// The sensor state is known, it is not still processing an earlier value,
  /// and the attempts are not used up.
  bool get _ready =>
      info.hasCalibrationBounds &&
      info.calibrationProcessing != G7CalibrationProcessing.inProgress &&
      record.attempts < CalibrationRecord.maxAttempts;
}

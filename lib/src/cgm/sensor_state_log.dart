import 'package:insulink/src/cgm/account_event_log.dart';
import 'package:insulink/src/cgm/cgm_connection.dart';

/// Logs the sensor's own status byte (warm-up, ok, sensor failed, session
/// expired, temporary issue) each time it changes, so the account can tell a
/// gap in the glucose history caused by the sensor from one caused by the
/// link. Raw byte as the value and the sensor type as the detail, because the
/// byte means something different on a G7 and a Libre 3.
///
/// Remembers the last byte in memory only: a restarted service logs the
/// current state once more, which reads as where the sensor stood then.
class SensorStateLog {
  int? _lastState;

  Future<void> observe(int state, SensorType type) async {
    if (state == _lastState) {
      return;
    }
    _lastState = state;
    await const AccountEventLog().record(
      'sensor_state',
      value: state,
      detail: type.wireKey,
    );
  }
}

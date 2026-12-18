import 'dart:async';
import 'dart:typed_data';

import '../protocol/calibration.dart';
import '../protocol/device_info.dart';
import 'calibration_gate.dart';
import 'calibration_record.dart';
import 'calibration_store.dart';

/// Writes one control frame on the open G7 link.
typedef ControlWrite = Future<void> Function(List<int> frame);

/// The G7 connection's calibration step. The link is up for about a second per
/// five-minute cycle, so the waiting entry is read off storage right after auth
/// ([prepare]) and goes out in the same window as the glucose reply ([offer]),
/// at most once per connect. Its reply is recorded and the `0x32` state asked
/// for again, so the page can follow the processing (`docs/CALIBRATION.md`).
class G7CalibrationSender {
  G7CalibrationSender({
    required this.log,
    required this.onChanged,
    this.store = const CalibrationStore(),
  });

  final void Function(String line) log;
  final void Function() onChanged;
  final CalibrationStore store;

  Future<CalibrationRecord?>? _pending;
  CalibrationRecord? _inFlight;
  bool _offeredThisConnect = false;

  /// Starts reading the waiting entry for [sensorKey] on a fresh connect.
  void prepare(String sensorKey) {
    _offeredThisConnect = false;
    _inFlight = null;
    _pending = _waitingFor(sensorKey);
  }

  Future<CalibrationRecord?> _waitingFor(String sensorKey) async {
    final record = await store.load();
    final ours = record != null && record.sensorKey == sensorKey;
    return ours && record.waiting ? record : null;
  }

  /// Called after this connect's glucose reply, and again when fresh `0x32`
  /// state arrives: sends, drops or keeps the waiting entry.
  Future<void> offer({
    required ControlWrite write,
    required G7DeviceInfo info,
    required int sensorNowSec,
    required DateTime receivedAt,
  }) async {
    final record = await _pending;
    if (record == null || _offeredThisConnect) {
      return;
    }
    final gate = CalibrationGate(
      record: record,
      info: info,
      sensorNowSec: sensorNowSec,
      receivedAt: receivedAt,
    );
    await _act(gate, write);
  }

  Future<void> _act(CalibrationGate gate, ControlWrite write) async {
    switch (gate.verdict) {
      case CalibrationVerdict.send:
        return _send(gate, write);
      case CalibrationVerdict.expire:
        return _settle(gate.record.expired(), 'calibration dropped: too old');
      case CalibrationVerdict.refuse:
        final reason = gate.refusal!;
        return _settle(
          gate.record.refused(reason),
          'calibration not sent: ${reason.wireName}',
        );
      case CalibrationVerdict.wait:
        return;
    }
  }

  Future<void> _send(CalibrationGate gate, ControlWrite write) async {
    _offeredThisConnect = true;
    final sent = gate.record.sent(gate.sensorAgeSec);
    _inFlight = sent;
    await store.update(sent);
    log('calibration: sending (attempt ${sent.attempts})');
    final request = G7CalibrateRequest(
      glucoseMgdl: sent.glucoseMgdl,
      sensorAgeSec: gate.sensorAgeSec,
    );
    await _write(write, request.bytes);
  }

  /// A failed write is only logged: the attempt is spent, and the next connect
  /// may try once more within [CalibrationRecord.validFor].
  Future<void> _write(ControlWrite write, List<int> frame) async {
    try {
      await write(frame);
    } on Object catch (error) {
      log('calibration write failed: $error');
    }
  }

  /// Handles the sensor's `0x34` reply; false when [frame] is something else.
  bool handleReply(Uint8List frame, ControlWrite write) {
    final reply = G7CalibrateReply.parse(frame);
    final sent = _inFlight;
    if (reply == null || sent == null) {
      return reply != null;
    }
    _inFlight = null;
    final answer = reply.accepted ? 'accepted' : 'refused';
    log('calibration $answer (result ${reply.result}, detail ${reply.detail})');
    unawaited(_settle(sent.answered(reply), null));
    unawaited(_write(write, const [0x32]));
    return true;
  }

  Future<void> _settle(CalibrationRecord outcome, String? line) async {
    _offeredThisConnect = true;
    _pending = Future.value(null);
    if (line != null) {
      log(line);
    }
    await store.update(outcome);
    onChanged();
  }
}

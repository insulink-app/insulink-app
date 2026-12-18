import 'dart:convert';

import '../protocol/calibration.dart';

/// Where a fingerstick calibration stands: still to go out on the next G7
/// connect, answered by the sensor, or dropped unsent because it grew too old.
enum CalibrationStage { waiting, accepted, rejected, expired }

/// One fingerstick calibration, from entry to the sensor's answer. It crosses
/// isolates through `CalibrationStore`: the sensor page writes it waiting, the
/// service isolate sends it and writes the outcome (`docs/CALIBRATION.md`).
class CalibrationRecord {
  const CalibrationRecord({
    required this.sensorKey,
    required this.glucoseMgdl,
    required this.takenAt,
    this.stage = CalibrationStage.waiting,
    this.attempts = 0,
    this.sensorAgeSec,
    this.refusal,
    this.lowConfidence = false,
  });

  /// A meter value older than this no longer describes the glucose the sensor
  /// measures, so it is dropped instead of sent (G7SensorKit and xDrip4iOS do
  /// the same).
  static const validFor = Duration(minutes: 5);

  /// One send, plus one more on the next connect when the first got no reply.
  static const maxAttempts = 2;

  final String sensorKey;
  final int glucoseMgdl;

  /// When the fingerstick was entered, which is the time sent to the sensor.
  final DateTime takenAt;
  final CalibrationStage stage;
  final int attempts;

  /// The fingerstick time on the sensor clock, as last sent.
  final int? sensorAgeSec;
  final G7CalibrationRefusal? refusal;
  final bool lowConfidence;

  bool get waiting => stage == CalibrationStage.waiting;

  bool isStale(DateTime now) => now.difference(takenAt) > validFor;

  /// Whether [other] is the same entry, possibly at another stage.
  bool sameEntry(CalibrationRecord other) =>
      other.sensorKey == sensorKey &&
      other.takenAt == takenAt &&
      other.glucoseMgdl == glucoseMgdl;

  CalibrationRecord sent(int sensorAgeSec) =>
      _copy(attempts: attempts + 1, sensorAgeSec: sensorAgeSec);

  /// The entry with the sensor's [reply]. A duplicate on a retry means the first
  /// send arrived and only its reply was lost, so it counts as accepted.
  CalibrationRecord answered(G7CalibrateReply reply) {
    final refused = reply.refusal;
    if (refused == null || _duplicateOfFirstSend(refused)) {
      return _copy(
        stage: CalibrationStage.accepted,
        lowConfidence: reply.lowConfidence,
      );
    }
    return _copy(stage: CalibrationStage.rejected, refusal: refused);
  }

  CalibrationRecord refused(G7CalibrationRefusal reason) =>
      _copy(stage: CalibrationStage.rejected, refusal: reason);

  CalibrationRecord expired() => _copy(stage: CalibrationStage.expired);

  bool _duplicateOfFirstSend(G7CalibrationRefusal refused) =>
      attempts > 1 &&
      (refused == G7CalibrationRefusal.duplicate ||
          refused == G7CalibrationRefusal.alreadyEntered);

  CalibrationRecord _copy({
    CalibrationStage? stage,
    int? attempts,
    int? sensorAgeSec,
    G7CalibrationRefusal? refusal,
    bool? lowConfidence,
  }) => CalibrationRecord(
    sensorKey: sensorKey,
    glucoseMgdl: glucoseMgdl,
    takenAt: takenAt,
    stage: stage ?? this.stage,
    attempts: attempts ?? this.attempts,
    sensorAgeSec: sensorAgeSec ?? this.sensorAgeSec,
    refusal: refusal ?? this.refusal,
    lowConfidence: lowConfidence ?? this.lowConfidence,
  );

  String encode() => jsonEncode({
    'sensor_key': sensorKey,
    'mgdl': glucoseMgdl,
    'taken_at': takenAt.millisecondsSinceEpoch,
    'stage': stage.name,
    'attempts': attempts,
    'sensor_age': sensorAgeSec,
    'refusal': refusal?.wireName,
    'low_confidence': lowConfidence,
  });

  /// The record in [raw], or null when it is absent or malformed.
  static CalibrationRecord? decode(String? raw) {
    try {
      return raw == null ? null : _fromJson(jsonDecode(raw) as Map);
    } on Object {
      return null;
    }
  }

  static CalibrationRecord _fromJson(Map json) => CalibrationRecord(
    sensorKey: json['sensor_key'] as String,
    glucoseMgdl: json['mgdl'] as int,
    takenAt: DateTime.fromMillisecondsSinceEpoch(json['taken_at'] as int),
    stage: CalibrationStage.values.byName(json['stage'] as String),
    attempts: json['attempts'] as int? ?? 0,
    sensorAgeSec: json['sensor_age'] as int?,
    refusal: G7CalibrationRefusal.fromWireName(json['refusal'] as String?),
    lowConfidence: json['low_confidence'] as bool? ?? false,
  );
}

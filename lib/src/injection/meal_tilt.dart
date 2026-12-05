import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// How the phone is held for the second meal photo, from its motion sensors:
/// the tilt (how steeply the back camera looks down: 90 from straight above,
/// 0 from the front) out of gravity in the accelerometer, and whether it is
/// held still out of the gyroscope. Once the tilt stays between [lowDegrees]
/// and [highDegrees] with the phone still for [_hold], [onReady] fires, once;
/// the camera then takes the photo by itself, no tap to shake it.
///
/// Both readings are smoothed ([_smoothing]), so a trembling hand neither
/// jitters the pointer nor breaks the hold.
class MealTilt extends ChangeNotifier {
  MealTilt({required this.onReady});

  static const lowDegrees = 30.0;
  static const highDegrees = 60.0;
  static const _hold = Duration(milliseconds: 600);
  static const _stillRadiansPerSecond = 0.3;
  static const _smoothing = 0.2;

  final VoidCallback onReady;
  double tiltDegrees = 90;
  double _turning = 0;
  DateTime? _readySince;
  bool _fired = false;
  StreamSubscription<AccelerometerEvent>? _gravity;
  StreamSubscription<GyroscopeEvent>? _rotation;

  bool get inBand => tiltDegrees >= lowDegrees && tiltDegrees <= highDegrees;

  bool get still => _turning < _stillRadiansPerSecond;

  /// How far the hold has run, from 0 to 1, for the ring that fills.
  double get holdShare {
    final since = _readySince;
    if (since == null) {
      return 0;
    }
    final held = DateTime.now().difference(since).inMilliseconds;
    return math.min(1, held / _hold.inMilliseconds);
  }

  void start() {
    _gravity = accelerometerEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen(_onGravity);
    _rotation = gyroscopeEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen(_onRotation);
  }

  /// The back camera's downward tilt for a gravity reading: flat on its back
  /// the phone measures gravity along its screen normal (90), held upright
  /// along its long edge (0).
  double tiltOf(double across, double along, double normal) {
    final level = math.sqrt(across * across + along * along);
    return math.atan2(normal, level) * 180 / math.pi;
  }

  void _onGravity(AccelerometerEvent event) {
    final measured = tiltOf(event.x, event.y, event.z);
    tiltDegrees += _smoothing * (measured - tiltDegrees);
    _check();
  }

  void _onRotation(GyroscopeEvent event) {
    final speed = math.sqrt(
      event.x * event.x + event.y * event.y + event.z * event.z,
    );
    _turning += _smoothing * (speed - _turning);
  }

  /// Starts, keeps or breaks the hold, and fires [onReady] once it lasted.
  void _check() {
    if (!inBand || !still) {
      _readySince = null;
    } else {
      _readySince ??= DateTime.now();
    }
    if (!_fired && holdShare >= 1) {
      _fired = true;
      onReady();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _gravity?.cancel();
    _rotation?.cancel();
    super.dispose();
  }
}

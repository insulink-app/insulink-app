import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';

/// A short video of the meal while the shutter is held, plus the stills taken
/// during it for the estimate. Only the stills leave the phone; the video is
/// played back in a loop while they are analysed ([MealClipLoop]).
///
/// The recording starts with [arm], paused at once. CameraX binds video to the
/// camera session only when a recording starts and unbinds it when one stops,
/// and both rebuild the session: the live picture froze for a second or more
/// on every hold and release. A paused recording keeps video bound, so a hold
/// only resumes it and a release only pauses it. The stop, with its rebuild,
/// runs behind the analysis overlay.
///
/// The stills come from the photo capture every [stillEvery], not from the
/// video: a frame read back from the video is the nearest keyframe, about one
/// a second, so more frames than seconds were copies of each other.
class MealClip {
  MealClip(this.camera);

  static const Duration longest = Duration(seconds: 5);
  static const Duration stillEvery = Duration(milliseconds: 500);

  /// The API takes ten images ([longest] / [stillEvery]).
  static const int mostStills = 10;

  final CameraController camera;
  final List<Uint8List> _stills = [];
  final Stopwatch _held = Stopwatch();
  late final Future<void> _armed;
  Future<void>? _resumed;
  Future<void>? _shooting;
  Timer? _limit;

  /// Starts the recording and pauses it, ready for [resume]. Throws when the
  /// camera cannot record.
  Future<void> arm() {
    return _armed = camera.startVideoRecording().then(
      (_) => camera.pauseVideoRecording(),
    );
  }

  /// Records from now on and calls [onLimit] after [longest]. A failure
  /// surfaces in [stop], which every hold ends with.
  void resume({required void Function() onLimit}) {
    _resumed = _armed.then((_) => camera.resumeVideoRecording()).then((_) {
      _held.start();
      _limit = Timer(longest, onLimit);
      _shooting = _shoot().catchError((Object _) {});
    })..ignore();
  }

  /// Ends the recording and returns its video with the stills, null when the
  /// recording failed or took no still. Waits for [resume] first, so a quick
  /// release cannot stop the hold before it started.
  Future<MealClipVideo?> stop() async {
    try {
      await _resumed;
      _limit?.cancel();
      _held.stop();
      await camera.pauseVideoRecording();
      await _shooting;
      final video = await camera.stopVideoRecording();
      if (_stills.isEmpty) {
        File(video.path).delete().ignore();
        return null;
      }
      return MealClipVideo(video.path, _held.elapsedMilliseconds, _stills);
    } catch (_) {
      return null;
    }
  }

  /// Takes a still every [stillEvery] while the shutter is held, the first at
  /// once, one after another as the camera takes one picture at a time. A
  /// failed still ends the series; the ones before it still count.
  Future<void> _shoot() async {
    while (_held.isRunning && _stills.length < mostStills) {
      final due = stillEvery * _stills.length - _held.elapsed;
      await Future<void>.delayed(due.isNegative ? Duration.zero : due);
      if (!_held.isRunning) {
        return;
      }
      _stills.add(await (await camera.takePicture()).readAsBytes());
    }
  }
}

/// What a hold recorded: the video file, how long the shutter was held, and
/// the stills for the estimate.
class MealClipVideo {
  MealClipVideo(this.path, this.heldMs, this.stills);

  final String path;
  final int heldMs;
  final List<Uint8List> stills;

  /// Deletes the video once nothing plays it any more.
  void discard() {
    File(path).delete().ignore();
  }
}

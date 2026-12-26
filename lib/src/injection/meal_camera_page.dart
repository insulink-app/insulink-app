import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:insulink/src/base/ink_dialog.dart';
import 'package:insulink/src/injection/meal_analysing_label.dart';
import 'package:insulink/src/injection/meal_analysing_overlay.dart';
import 'package:insulink/src/injection/meal_analysis_progress.dart';
import 'package:insulink/src/injection/meal_camera_parts.dart';
import 'package:insulink/src/injection/meal_camera_setup.dart';
import 'package:insulink/src/injection/meal_clip.dart';
import 'package:insulink/src/injection/meal_clip_loop.dart';
import 'package:insulink/src/injection/meal_done_haptics.dart';
import 'package:insulink/src/injection/photo_estimate.dart';
import 'package:insulink/src/injection/photo_estimate_limit.dart';
import 'package:insulink/src/injection/photo_estimate_run.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Opens the meal camera and returns the estimate of the photos taken there,
/// or null when the user backed out.
Future<PhotoEstimate?> photographMeal(BuildContext context) {
  return Navigator.of(context).push<PhotoEstimate>(
    MaterialPageRoute(builder: (_) => const MealCameraPage()),
  );
}

/// Full-screen camera for the bolus calculator, in the barcode scanner's look:
/// the live picture, close and torch at the top, a round shutter at the foot
/// ([MealCameraSetup] opens it, zoom and light included).
///
/// A tap on the shutter takes one photo. Holding it records a short video
/// ([MealClip]) whose stills go to the server instead, so the model sees the
/// plate from several angles, and the video loops on screen
/// ([MealClipLoop]). The photo or the video then stays under
/// [MealAnalysingOverlay] while the server
/// estimates them, with the upload and the expected time in the foot
/// ([MealAnalysisProgress]). The answer buzzes the phone ([MealDoneHaptics]).
/// A failed estimate, or one that saw no food, says so and hands back the
/// live picture. The estimate itself runs in a service
/// isolate where one can take it ([PhotoEstimateRun]), which also records the
/// meal for the missing-bolus warning. "New photo" calls the estimate off,
/// and so does leaving the page ([PhotoEstimateRun]), so the server stops.
///
/// With [next] it is the first step of the bolus flow: a "manual" button sits
/// under the shutter, and the estimate, or null for the manual choice or a
/// camera that would not open, replaces the camera with the page [next] builds.
class MealCameraPage extends StatefulWidget {
  const MealCameraPage({super.key, this.next});

  /// The page a photo or the manual choice leads to. Null pops the estimate
  /// back to whoever pushed the camera instead.
  final Widget Function(PhotoEstimate? estimate)? next;

  @override
  State<MealCameraPage> createState() => _MealCameraPageState();
}

class _MealCameraPageState extends State<MealCameraPage> with MealCameraSetup {
  final List<Uint8List> _photos = [];
  MealAnalysisProgress? _progress;
  PhotoEstimateRun? _run;
  bool _shooting = false;
  bool _recording = false;

  /// What the last hold recorded, looping while its stills are analysed.
  MealClipVideo? _video;

  @override
  void initState() {
    super.initState();
    openCamera(
      onFailure: () => _fail('injection.photo.no_camera', leave: true),
    );
  }

  @override
  void dispose() {
    _run?.cancel();
    _progress?.dispose();
    _video?.discard();
    _closeCamera();
    super.dispose();
  }

  /// Stops the armed clip, then closes the camera.
  void _closeCamera() {
    final current = camera;
    final armed = clip;
    if (current == null) {
      return;
    }
    if (armed == null) {
      current.dispose();
      return;
    }
    armed.close().whenComplete(current.dispose).ignore();
  }

  /// Takes the photo and asks the server about it.
  Future<void> _shutter() async {
    final photo = await _takePhoto();
    if (photo == null) {
      return;
    }
    _photos.add(photo);
    final (run, progress) = _beginAnalysis();
    await _estimate(run, progress);
  }

  /// Resumes the armed clip when the shutter is held.
  void _startClip() {
    final armed = clip;
    if (armed == null || _shooting || _recording) {
      return;
    }
    HapticFeedback.mediumImpact().ignore();
    armed.resume(onLimit: _endClip);
    setState(() => _recording = true);
  }

  /// Ends the clip on release or at [MealClip.longest]: the analysis covers
  /// the live picture at once, the stop and the next clip's arming run behind
  /// it, then the video loops and its stills are estimated. No still says the
  /// estimate failed.
  Future<void> _endClip() async {
    final armed = clip;
    if (!mounted || armed == null || !_recording) {
      return;
    }
    HapticFeedback.mediumImpact().ignore();
    clip = null;
    final (run, progress) = _beginAnalysis();
    final video = await armed.stop();
    rearmClip().ignore();
    if (!mounted || run.cancelled) {
      video?.discard();
      return;
    }
    if (video == null) {
      await _fail('injection.photo.failed');
      return;
    }
    setState(() {
      _video = video;
      _photos.addAll(video.stills);
    });
    await _estimate(run, progress);
  }

  /// One shot with a short tick in the hand; null while one is already being
  /// taken or the page left.
  Future<Uint8List?> _takePhoto() async {
    final current = camera;
    if (current == null || _shooting) {
      return null;
    }
    _shooting = true;
    try {
      final photo = await (await current.takePicture()).readAsBytes();
      HapticFeedback.mediumImpact().ignore();
      return mounted ? photo : null;
    } finally {
      _shooting = false;
    }
  }

  /// Puts the analysis over the picture and switches the torch off.
  (PhotoEstimateRun, MealAnalysisProgress) _beginAnalysis() {
    final progress = MealAnalysisProgress()..start(context);
    final run = PhotoEstimateRun();
    setState(() {
      _progress = progress;
      _run = run;
      _recording = false;
    });
    torchOff();
    return (run, progress);
  }

  /// Asks the server about the photos and hands its answer on.
  Future<void> _estimate(
    PhotoEstimateRun run,
    MealAnalysisProgress progress,
  ) async {
    try {
      final estimate = await run.result(
        context,
        List.of(_photos),
        onUploadProgress: progress.onUploaded,
      );
      await _answer(run, estimate);
    } on PhotoEstimateLimit catch (limit) {
      if (mounted && !run.cancelled) {
        await _fail(
          'injection.photo.limit',
          message: limit.resetText(context),
          leave: widget.next != null,
        );
      }
    }
  }

  /// Hands a found meal on, or says why there is none, with a buzz either way:
  /// the wait is long enough to look away from the phone.
  Future<void> _answer(PhotoEstimateRun run, PhotoEstimate? estimate) async {
    if (!mounted || run.cancelled) {
      return;
    }
    const MealDoneHaptics().play().ignore();
    if (estimate == null || !estimate.hasFood) {
      _fail(
        estimate == null ? 'injection.photo.failed' : 'injection.photo.no_food',
        leave: estimate == null && widget.next != null,
      );
      return;
    }
    _finish(estimate);
  }

  /// Calls the running estimate off and goes back to the live picture.
  void _retake() {
    _run?.cancel();
    _progress?.dispose();
    _video?.discard();
    setState(() {
      _photos.clear();
      _progress = null;
      _run = null;
      _video = null;
    });
  }

  /// Hands [estimate] on: to the [MealCameraPage.next] page in place of the
  /// camera, else back to the caller.
  void _finish(PhotoEstimate? estimate) {
    final next = widget.next;
    if (next == null) {
      Navigator.of(context).pop(estimate);
      return;
    }
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => next(estimate)));
  }

  /// Says what went wrong, with an optional resolved [message] under it, then
  /// either leaves or goes back to the live picture once the dialog is closed.
  /// A failed or limited estimate in the bolus flow leaves to manual entry, as
  /// another photo would most likely fail the same way.
  Future<void> _fail(
    String messageKey, {
    bool leave = false,
    String? message,
  }) async {
    if (!mounted) {
      return;
    }
    await InkDialog(
      icon: PhosphorIconsBold.warningCircle,
      tone: InkDialogTone.danger,
      titleKey: messageKey,
      content: message == null
          ? null
          : Text(message, textAlign: TextAlign.center),
    ).show(context);
    if (!mounted) {
      return;
    }
    if (leave) {
      return _finish(null);
    }
    _retake();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final analysing = progress != null;
    return MealCameraFrame(
      zoomLabel: analysing ? null : zoom?.label,
      torch: torch,
      onTorch: camera == null || analysing ? null : toggleTorch,
      onShutter: camera == null || analysing ? null : _shutter,
      onHoldStart: clip == null || analysing ? null : _startClip,
      onHoldEnd: _endClip,
      recording: _recording,
      onManual: widget.next == null || analysing || _photos.isNotEmpty
          ? null
          : () => _finish(null),
      onRetake: analysing ? _retake : null,
      status: analysing ? MealAnalysingLabel(progress: progress) : null,
      picture: analysing
          ? MealAnalysingOverlay(
              photos: _photos,
              progress: progress,
              picture: _clipPicture(),
            )
          : _live(),
    );
  }

  /// The video while a clip is analysed, the live picture until it plays;
  /// null for a photo.
  Widget? _clipPicture() {
    final current = camera;
    final preview = current == null
        ? const SizedBox.shrink()
        : CameraPreview(current);
    if (_video case final video?) {
      return MealClipLoop(video: video, placeholder: preview);
    }
    return _photos.isEmpty ? preview : null;
  }

  Widget _live() {
    final current = camera;
    if (current == null) {
      return const SizedBox.shrink();
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: swipeZoom,
      child: MealCameraPreview(camera: current),
    );
  }
}

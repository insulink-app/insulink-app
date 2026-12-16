import 'dart:io';

import 'package:flutter/material.dart';
import 'package:insulink/src/injection/meal_clip.dart';
import 'package:video_player/video_player.dart';

/// The held-shutter video, played silently in a loop where the live picture
/// was while its stills are analysed; [placeholder] until it plays. Each loop
/// starts at the hold's first frame, after the few frames the recording took
/// while it was being armed ([MealClip.arm]).
///
/// ponytail: forward loop only, as the player cannot play backwards; a
/// back-and-forth loop would need the frames decoded into memory.
class MealClipLoop extends StatefulWidget {
  const MealClipLoop({
    super.key,
    required this.video,
    required this.placeholder,
  });

  final MealClipVideo video;
  final Widget placeholder;

  @override
  State<MealClipLoop> createState() => _MealClipLoopState();
}

class _MealClipLoopState extends State<MealClipLoop> {
  late final VideoPlayerController _player = VideoPlayerController.file(
    File(widget.video.path),
  );
  Duration _start = Duration.zero;
  bool _playing = false;
  bool _rewinding = false;

  @override
  void initState() {
    super.initState();
    _open().catchError((Object _) {});
  }

  Future<void> _open() async {
    await _player.initialize();
    final held = Duration(milliseconds: widget.video.heldMs);
    final preRoll = _player.value.duration - held;
    _start = preRoll.isNegative ? Duration.zero : preRoll;
    await _player.setVolume(0);
    await _player.seekTo(_start);
    _player.addListener(_loopAtEnd);
    await _player.play();
    if (mounted) {
      setState(() => _playing = true);
    }
  }

  /// Back to the hold's first frame once the end is reached, once per end.
  Future<void> _loopAtEnd() async {
    if (!_player.value.isCompleted || _rewinding) {
      return;
    }
    _rewinding = true;
    await _player.seekTo(_start);
    await _player.play();
    _rewinding = false;
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: _playing
          ? AspectRatio(
              aspectRatio: _player.value.aspectRatio,
              child: VideoPlayer(_player),
            )
          : widget.placeholder,
    );
  }
}

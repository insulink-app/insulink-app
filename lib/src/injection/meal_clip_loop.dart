import 'dart:io';

import 'package:flutter/material.dart';
import 'package:insulink/src/injection/meal_clip.dart';
import 'package:video_player/video_player.dart';

/// The held-shutter video, played silently in a loop where the live picture
/// was while its stills are analysed; [placeholder] until it plays.
///
/// ponytail: each loop opens with the few frames recorded while the clip was
/// armed ([MealClip.arm]), a flicker of well under a second. Seeking past them
/// raced the player's own end handling and froze the loop now and then.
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
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _open().catchError((Object _) {});
  }

  Future<void> _open() async {
    await _player.initialize();
    await _player.setVolume(0);
    await _player.setLooping(true);
    await _player.play();
    if (mounted) {
      setState(() => _playing = true);
    }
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

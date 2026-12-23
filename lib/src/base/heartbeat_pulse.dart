import 'package:flutter/material.dart';

/// Scales its child with a continuous double-thump heartbeat (the classic
/// lub-dub), one per beat at [bpm]. Self-driving (repeats forever) — the parent
/// shows it only while a live heart rate is streaming.
class HeartbeatPulse extends StatefulWidget {
  const HeartbeatPulse({super.key, required this.bpm, required this.child});

  /// The heart rate to beat at, in beats per minute.
  final int bpm;

  final Widget child;

  @override
  State<HeartbeatPulse> createState() => _HeartbeatPulseState();
}

class _HeartbeatPulseState extends State<HeartbeatPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _beat,
  )..repeat();

  /// The length of one beat. The rate is clamped to a plausible human range, so
  /// a bogus 0 from the band neither divides by zero nor freezes the heart.
  Duration get _beat => Duration(
    milliseconds: Duration.millisecondsPerMinute ~/ widget.bpm.clamp(30, 240),
  );

  // Two quick thumps early in the cycle, then rest — the classic lub-dub.
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.18), weight: 12),
    TweenSequenceItem(tween: Tween(begin: 1.18, end: 1.0), weight: 12),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.12), weight: 12),
    TweenSequenceItem(tween: Tween(begin: 1.12, end: 1.0), weight: 12),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 52),
  ]).animate(_controller);

  /// Adopts a changed rate. Repeating picks up at the controller's current
  /// value, so the beat under way changes speed instead of starting over.
  @override
  void didUpdateWidget(HeartbeatPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bpm != widget.bpm) {
      _controller
        ..duration = _beat
        ..repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(scale: _scale, child: widget.child);
  }
}

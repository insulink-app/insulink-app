import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Paints the line of [readings] and the light on it at [sweep]. The light
/// enters from before the first reading and its tail leaves past the last, so
/// the loop starts and ends on the quiet line and shows no seam.
class AiGlucoseTracePainter extends CustomPainter {
  AiGlucoseTracePainter({
    required this.readings,
    required this.sweep,
    required this.faint,
    required this.accent,
  }) : super(repaint: sweep);

  final Map<int, int> readings;
  final Animation<double> sweep;
  final Color faint;
  final Color accent;

  /// Minutes without a reading after which the line breaks.
  static const _gapMinutes = 20;

  /// The least mg/dL the height spans, so a calm day stays a calm line.
  static const _leastSpan = 80;

  /// The tail's share of the width.
  static const _tail = 0.45;
  static const _inset = 6.0;

  /// The way over which the glowing point grows in and shrinks away.
  static const _growth = 16.0;

  List<Offset> _points = const [];
  Path _line = Path();
  Size? _measured;

  @override
  void paint(Canvas canvas, Size size) {
    if (_measured != size) {
      _measure(size);
    }
    canvas.drawPath(_line, _stroke(1.5)..color = faint);
    final head = sweep.value * (1 + _tail) * size.width;
    if (head > 0) {
      canvas.drawPath(_line, _stroke(2.5)..shader = _light(head, size));
      _paintHead(canvas, head);
    }
  }

  Paint _stroke(double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// Clear at the tail's end, full accent at the head, nothing ahead of it.
  Shader _light(double head, Size size) {
    final tail = _tail * size.width;
    final clear = accent.withValues(alpha: 0);
    return LinearGradient(
      colors: [clear, accent.withValues(alpha: 0.25), accent, clear],
      stops: const [0, 0.5, 0.995, 1],
    ).createShader(Rect.fromLTWH(head - tail, 0, tail, size.height));
  }

  /// The glowing point, growing in at the first reading and shrinking away at
  /// the last.
  void _paintHead(Canvas canvas, double head) {
    final next = _points.indexWhere((point) => point.dx >= head);
    if (next <= 0) {
      return;
    }
    final before = _points[next - 1];
    final after = _points[next];
    final share = (head - before.dx) / math.max(after.dx - before.dx, 0.001);
    final centre = Offset.lerp(before, after, share)!;
    final toEnd = math.min(head - _points.first.dx, _points.last.dx - head);
    final grown = (toEnd / _growth).clamp(0.0, 1.0);
    final glow = accent.withValues(alpha: 0.2);
    canvas.drawCircle(centre, 6 * grown, Paint()..color = glow);
    canvas.drawCircle(centre, 3 * grown, Paint()..color = accent);
  }

  void _measure(Size size) {
    final minutes = readings.keys.toList();
    final lowest = readings.values.reduce(math.min);
    final highest = readings.values.reduce(math.max);
    final span = math.max(highest - lowest, _leastSpan);
    final middle = (highest + lowest) / 2;
    final width = size.width - 2 * _inset;
    final height = size.height - 2 * _inset;
    final length = math.max(minutes.last - minutes.first, 1);
    _points = [
      for (final reading in readings.entries)
        Offset(
          _inset + (reading.key - minutes.first) / length * width,
          size.height / 2 - (reading.value - middle) / span * height,
        ),
    ];
    _line = _connect(minutes);
    _measured = size;
  }

  Path _connect(List<int> minutes) {
    final path = Path()..moveTo(_points.first.dx, _points.first.dy);
    for (var index = 1; index < _points.length; index++) {
      final point = _points[index];
      if (minutes[index] - minutes[index - 1] > _gapMinutes) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path;
  }

  @override
  bool shouldRepaint(AiGlucoseTracePainter old) =>
      old.readings != readings || old.faint != faint || old.accent != accent;
}

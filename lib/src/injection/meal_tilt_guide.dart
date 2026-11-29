import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:insulink/src/injection/meal_tilt.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// Over the live picture while the second photo is wanted: a quarter dial from
/// the front (0, right) to straight above (90, top) with the wanted band lit in
/// the accent, a pointer at the phone's tilt ([MealTilt]), and around the dial's
/// hub a ring that fills while the phone is held still in the band. When it is
/// full the photo is taken. One line under it says what to do.
class MealTiltGuide extends StatelessWidget {
  const MealTiltGuide({super.key, required this.tilt});

  final MealTilt tilt;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: ListenableBuilder(
          listenable: tilt,
          builder: (context, _) => DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black45,
              borderRadius: BorderRadius.circular(InkRadius.panel),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  CustomPaint(
                    size: const Size(150, 110),
                    painter: _TiltDialPainter(
                      tiltDegrees: tilt.tiltDegrees,
                      inBand: tilt.inBand,
                      holdShare: tilt.holdShare,
                      accent: context.ink.accent,
                    ),
                  ),
                  LocaleText(
                    tilt.inBand
                        ? 'injection.photo.front.hold'
                        : 'injection.photo.front.tilt',
                    textAlign: TextAlign.center,
                    style: InkText.label.copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The dial itself. The hub sits bottom left; an angle of 0 points right
/// (from the front) and 90 straight up (from above).
class _TiltDialPainter extends CustomPainter {
  _TiltDialPainter({
    required this.tiltDegrees,
    required this.inBand,
    required this.holdShare,
    required this.accent,
  });

  final double tiltDegrees;
  final bool inBand;
  final double holdShare;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final hub = Offset(20, size.height - 12);
    final radius = math.min(size.width - 30, size.height - 20);
    final arc = Rect.fromCircle(center: hub, radius: radius);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 8;
    canvas.drawArc(
      arc,
      -math.pi / 2,
      math.pi / 2,
      false,
      track..color = Colors.white24,
    );
    final bandStart = -_radians(MealTilt.highDegrees);
    final bandSweep = _radians(MealTilt.highDegrees - MealTilt.lowDegrees);
    canvas.drawArc(arc, bandStart, bandSweep, false, track..color = accent);
    _pointer(canvas, hub, radius);
    _holdRing(canvas, hub);
  }

  void _pointer(Canvas canvas, Offset hub, double radius) {
    final angle = -_radians(tiltDegrees.clamp(0, 90));
    final tip = hub + Offset(math.cos(angle), math.sin(angle)) * (radius + 6);
    final paint = Paint()
      ..color = inBand ? accent : Colors.white
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(hub, tip, paint);
    canvas.drawCircle(tip, 5, paint);
  }

  void _holdRing(Canvas canvas, Offset hub) {
    final ring = Rect.fromCircle(center: hub, radius: 11);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(hub, 11, paint..color = Colors.white24);
    canvas.drawArc(
      ring,
      -math.pi / 2,
      2 * math.pi * holdShare,
      false,
      paint..color = accent,
    );
  }

  double _radians(double degrees) => degrees * math.pi / 180;

  @override
  bool shouldRepaint(_TiltDialPainter oldDelegate) =>
      oldDelegate.tiltDegrees != tiltDegrees ||
      oldDelegate.holdShare != holdShare ||
      oldDelegate.inBand != inBand;
}

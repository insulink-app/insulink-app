import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// The four-pointed sparkle of the AI features, turning a quarter and
/// breathing once per cycle of [motion]. A quarter turn of a four-pointed star
/// lands on itself, so the loop has no visible seam.
class AiSparkle extends StatelessWidget {
  const AiSparkle({super.key, required this.motion, this.size = 22});

  final Animation<double> motion;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      PhosphorIconsFill.sparkle,
      size: size,
      color: context.ink.accent,
    );
    return AnimatedBuilder(
      animation: motion,
      child: icon,
      builder: (context, child) {
        final cycle = Curves.easeInOut.transform(motion.value);
        return Transform.rotate(
          angle: cycle * math.pi / 2,
          child: Transform.scale(
            scale: 0.8 + 0.2 * math.sin(motion.value * math.pi),
            child: child,
          ),
        );
      },
    );
  }
}

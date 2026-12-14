import 'package:flutter/material.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// A muted status line with a band of the accent colour running across it once
/// per cycle of [motion], so a wait reads as work going on.
class AiShimmerText extends StatelessWidget {
  const AiShimmerText({super.key, required this.motion, required this.text});

  final Animation<double> motion;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ink = context.ink;
    final line = Text(
      text,
      style: const TextStyle(fontSize: 13, height: 1.3, color: Colors.white),
    );
    return AnimatedBuilder(
      animation: motion,
      child: line,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) => _band(ink.muted, ink.accent).createShader(
          bounds,
        ),
        child: child,
      ),
    );
  }

  /// The band starts left of the text and leaves it on the right, each end of
  /// the cycle fully muted.
  LinearGradient _band(Color muted, Color accent) {
    final offset = -3 + 4 * motion.value;
    return LinearGradient(
      begin: Alignment(offset, 0),
      end: Alignment(offset + 2, 0),
      colors: [muted, accent, muted],
    );
  }
}

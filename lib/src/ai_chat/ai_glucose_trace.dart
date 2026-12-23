import 'package:flutter/material.dart';
import 'package:insulink/src/ai_chat/ai_glucose_trace_painter.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// A faint glucose line with a light gliding along it and fading out behind
/// itself. A still line when the system asks for no animation.
class AiGlucoseTrace extends StatefulWidget {
  const AiGlucoseTrace({super.key, required this.readings});

  /// Glucose in mg/dL keyed by epoch minute, oldest first, never empty.
  final Map<int, int> readings;

  @override
  State<AiGlucoseTrace> createState() => _AiGlucoseTraceState();
}

class _AiGlucoseTraceState extends State<AiGlucoseTrace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sweep.reset();
    } else if (!_sweep.isAnimating) {
      _sweep.repeat();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return RepaintBoundary(
      child: SizedBox(
        height: 52,
        width: double.infinity,
        child: CustomPaint(
          painter: AiGlucoseTracePainter(
            readings: widget.readings,
            sweep: _sweep,
            faint: onSurface.withValues(alpha: 0.16),
            accent: context.ink.accent,
          ),
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// While the review runs: the 24 hours of the basal profile in use as faint
/// bars, the same bars the answer's preview draws, with a reading head in the
/// accent passing over them hour by hour. Still bars under reduced motion.
class AiProfileScan extends StatefulWidget {
  const AiProfileScan({super.key, required this.rates});

  final List<double> rates;

  @override
  State<AiProfileScan> createState() => _AiProfileScanState();
}

class _AiProfileScanState extends State<AiProfileScan>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sweep.stop();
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
    return SizedBox(
      height: 48,
      child: CustomPaint(
        size: Size.infinite,
        painter: _ProfileScanPainter(
          rates: widget.rates,
          sweep: _sweep,
          faint: Theme.of(
            context,
          ).colorScheme.onSurface.withValues(alpha: 0.12),
          accent: context.ink.accent,
          scanning: !MediaQuery.disableAnimationsOf(context),
        ),
      ),
    );
  }
}

/// Paints the bars; the head is three hours wide and enters and leaves past
/// the ends, so the loop starts and ends on quiet bars.
class _ProfileScanPainter extends CustomPainter {
  _ProfileScanPainter({
    required this.rates,
    required this.sweep,
    required this.faint,
    required this.accent,
    required this.scanning,
  }) : super(repaint: sweep);

  final List<double> rates;
  final Animation<double> sweep;
  final Color faint;
  final Color accent;
  final bool scanning;

  static const _headWidth = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    final top = rates.fold<double>(0, math.max);
    final slot = size.width / rates.length;
    final head = sweep.value * (rates.length + 2 * _headWidth) - _headWidth;
    for (var hour = 0; hour < rates.length; hour++) {
      final lit = scanning ? _lit(hour + 0.5, head) : 0.0;
      final share = top <= 0 ? 0.15 : math.max(rates[hour] / top, 0.15);
      final height = size.height * share * (0.9 + 0.1 * lit);
      final bar = RRect.fromLTRBR(
        hour * slot + 1,
        size.height - height,
        (hour + 1) * slot - 1,
        size.height,
        const Radius.circular(2),
      );
      canvas.drawRRect(bar, Paint()..color = Color.lerp(faint, accent, lit)!);
    }
  }

  double _lit(double hourCentre, double head) {
    final distance = (hourCentre - head).abs() / _headWidth;
    return distance >= 1 ? 0 : Curves.easeOut.transform(1 - distance);
  }

  @override
  bool shouldRepaint(_ProfileScanPainter old) =>
      old.rates != rates || old.faint != faint || old.accent != accent;
}

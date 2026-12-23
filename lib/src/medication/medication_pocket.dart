import 'package:flutter/material.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// One pocket of the blister: how a single dose looks wherever it is drawn.
///
/// Every status differs in shape, not only in colour: a tick, a bar, a dot
/// for a dose that is waiting, and an empty ring for one still to come.
class MedicationPocket extends StatelessWidget {
  const MedicationPocket({super.key, required this.status, this.size = 26});

  final DoseStatus status;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.ink;
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _fill(colors),
        border: Border.all(color: _rim(colors), width: 2),
      ),
      child: _mark(colors),
    );
  }

  Color _fill(InsulinkColors colors) => switch (status) {
    DoseStatus.taken => colors.accent,
    DoseStatus.skipped => colors.line,
    DoseStatus.due => colors.highSoft,
    DoseStatus.upcoming => colors.line.withValues(alpha: 0),
  };

  Color _rim(InsulinkColors colors) => switch (status) {
    DoseStatus.taken => colors.accent,
    DoseStatus.due => colors.high,
    DoseStatus.upcoming => colors.muted.withValues(alpha: 0.7),
    DoseStatus.skipped => colors.line,
  };

  Widget? _mark(InsulinkColors colors) => switch (status) {
    DoseStatus.taken => Icon(
      PhosphorIconsBold.check,
      size: size * 0.54,
      color: colors.onAccent,
    ),
    DoseStatus.skipped => Icon(
      PhosphorIconsBold.minus,
      size: size * 0.54,
      color: colors.muted,
    ),
    DoseStatus.due => Container(
      width: size * 0.26,
      height: size * 0.26,
      decoration: BoxDecoration(shape: BoxShape.circle, color: colors.high),
    ),
    DoseStatus.upcoming => null,
  };
}

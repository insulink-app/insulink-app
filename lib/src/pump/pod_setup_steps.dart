import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/theme/status_colors.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// What to have ready before the first activation: three short steps in a
/// tinted inset, then the one consequence worth knowing, that pairing takes the
/// pod away from the PDM.
class PodSetupSteps extends StatelessWidget {
  const PodSetupSteps({super.key});

  static const _steps = [
    (PhosphorIconsBold.drop, 'pump.status.no_pod_steps.fill'),
    (PhosphorIconsBold.handPalm, 'pump.status.no_pod_steps.body'),
    (PhosphorIconsBold.fingerprint, 'pump.status.no_pod_steps.fingerprint'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              for (final (icon, key) in _steps) _PodSetupStepRow(icon, key),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _PodPdmNote(color: context.warning),
      ],
    );
  }
}

/// One step: a small badge glyph and a single line of text.
class _PodSetupStepRow extends StatelessWidget {
  const _PodSetupStepRow(this.icon, this.textKey);

  final IconData icon;
  final String textKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: LocaleText(
              textKey,
              style: TextStyle(fontSize: 14, color: scheme.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}

/// The PDM consequence, set apart with a warning glyph so it is not lost.
class _PodPdmNote extends StatelessWidget {
  const _PodPdmNote({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(PhosphorIconsBold.warningCircle, size: 16, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: LocaleText(
            'pump.status.no_pod_pdm',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

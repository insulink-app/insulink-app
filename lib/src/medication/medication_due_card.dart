import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/medication/medication_clock.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_page.dart';
import 'package:insulink/src/medication/medication_state.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

/// The overview card for doses whose time has come, one planned time at once.
/// Renders nothing while none is waiting. A tap opens the page, which is also
/// where a dose is left out.
class MedicationDueCard extends StatelessWidget {
  const MedicationDueCard({super.key});

  @override
  Widget build(BuildContext context) {
    final schedule = context.watch<MedicationState>().schedule;
    return MedicationClock(
      builder: (context, now) {
        final due = schedule.dueAt(now);
        if (due.isEmpty) {
          return const SizedBox.shrink();
        }
        final first = due.first.time;
        return _card(context, [
          for (final dose in due)
            if (dose.time == first) dose,
        ]);
      },
    );
  }

  void _take(BuildContext context, List<MedicationDose> doses) {
    HapticFeedback.lightImpact();
    context.read<MedicationState>().note(
      doses,
      MedicationIntake(atMs: DateTime.now().millisecondsSinceEpoch),
    );
  }

  Widget _card(BuildContext context, List<MedicationDose> doses) {
    final colors = context.ink;
    return Padding(
      padding: const EdgeInsets.only(bottom: InkSpace.panelMargin),
      child: Material(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(InkRadius.panel),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const MedicationPage()),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              spacing: 12,
              children: [
                Icon(
                  PhosphorIconsFill.pill,
                  size: 22,
                  color: colors.accentText,
                ),
                Expanded(child: _texts(context, doses, colors)),
                FilledButton(
                  onPressed: () => _take(context, doses),
                  child: const LocaleText('medication.taken'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _texts(
    BuildContext context,
    List<MedicationDose> doses,
    InsulinkColors colors,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 3,
    children: [
      for (final dose in doses)
        Text(dose.label, style: InkText.row.copyWith(color: colors.text)),
      Text(
        Locales.string(
          context,
          'medication.open_since',
          params: [doses.first.clock],
        ),
        style: InkText.caption.copyWith(color: colors.accentText),
      ),
    ],
  );
}

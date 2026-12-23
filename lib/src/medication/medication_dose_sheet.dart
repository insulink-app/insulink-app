import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/ink_sheet.dart';
import 'package:insulink/src/base/list_row.dart';
import 'package:insulink/src/base/relative_day.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_state.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

/// What happened to one dose: taken, skipped, or open again. The way to answer
/// for a day gone by, and to leave a dose out on purpose.
Future<void> showMedicationDoseSheet(
  BuildContext context,
  MedicationDose dose,
) => showInkSheet(
  context: context,
  builder: (_) => MedicationDoseSheet(dose: dose),
);

class MedicationDoseSheet extends StatelessWidget {
  const MedicationDoseSheet({super.key, required this.dose});

  final MedicationDose dose;

  Future<void> _note(BuildContext context, MedicationIntake? intake) async {
    HapticFeedback.lightImpact();
    Navigator.of(context).pop();
    await context.read<MedicationState>().note([dose], intake);
  }

  /// A dose answered for on a later day counts at its planned time: "now" would
  /// put yesterday's dose on today.
  MedicationIntake _intake({required bool skipped}) {
    final now = DateTime.now();
    final sameDay = DateUtils.isSameDay(now, dose.day);
    return MedicationIntake(
      atMs: (sameDay ? now : dose.time).millisecondsSinceEpoch,
      skipped: skipped,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.ink;
    return InkSheet(
      title: Text(
        dose.label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: InkText.bigValue.copyWith(fontSize: 20, height: 1.2),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 14),
              child: Text(
                '${RelativeDay(dose.day).label(context)}, ${dose.clock}',
                style: InkText.label.copyWith(color: colors.muted),
              ),
            ),
            InkPanel.list(color: colors.ground, rows: _answers(context)),
            if (dose.statusAt(DateTime.now()) == DoseStatus.due)
              _missedHint(colors),
          ],
        ),
      ),
    );
  }

  List<Widget> _answers(BuildContext context) => [
    if (dose.isOpen || dose.intake!.skipped)
      ListRow(
        icon: PhosphorIconsBold.check,
        title: Locales.string(context, 'medication.taken'),
        onTap: () => _note(context, _intake(skipped: false)),
      ),
    if (dose.isOpen || !dose.intake!.skipped)
      ListRow(
        icon: PhosphorIconsBold.minus,
        title: Locales.string(context, 'medication.skipped'),
        tone: ListRowTone.neutral,
        onTap: () => _note(context, _intake(skipped: true)),
      ),
    if (!dose.isOpen)
      ListRow(
        icon: PhosphorIconsBold.arrowCounterClockwise,
        title: Locales.string(context, 'medication.reopen'),
        tone: ListRowTone.neutral,
        onTap: () => _note(context, null),
      ),
  ];

  /// Shown where the thought of catching up comes up. The app knows neither the
  /// drug nor its rules, so it names who does instead of advising.
  Widget _missedHint(InsulinkColors colors) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 14, 8, 4),
    child: LocaleText(
      'medication.missed_hint',
      style: InkText.label.copyWith(color: colors.muted, height: 1.4),
    ),
  );
}

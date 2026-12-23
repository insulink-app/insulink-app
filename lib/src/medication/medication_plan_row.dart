import 'package:flutter/material.dart';
import 'package:insulink/src/base/list_row.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_editor_sheet.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// One medication of the plan: dose and times, and which day of taking it this
/// is. Opens the editor.
class MedicationPlanRow extends StatelessWidget {
  const MedicationPlanRow({
    super.key,
    required this.medication,
    required this.now,
  });

  final Medication medication;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final phase = medication.phaseOn(now) ?? medication.phases.first;
    return ListRow(
      icon: PhosphorIconsBold.pill,
      tone: medication.isStopped ? ListRowTone.neutral : ListRowTone.accent,
      title: medication.name,
      subtitle: medication.isStopped
          ? _span(context)
          : '${phase.dose}, ${phase.times}',
      trailing: medication.isStopped ? null : _since(context),
      onTap: () => showMedicationEditor(context, existing: medication),
    );
  }

  Widget _since(BuildContext context) => Text(
    _day < 1
        ? Locales.string(
            context,
            'medication.from_day',
            params: [_date(context, medication.start)],
          )
        : Locales.string(context, 'medication.day_count', params: ['$_day']),
    style: InkText.label.copyWith(color: context.ink.muted),
  );

  /// Day 1 is the start itself. Counted between UTC midnights, local ones are
  /// 23 hours apart in spring.
  int get _day {
    final start = medication.start;
    return DateTime.utc(
          now.year,
          now.month,
          now.day,
        ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
        1;
  }

  String _span(BuildContext context) => Locales.string(
    context,
    'medication.span',
    params: [
      _date(context, medication.start),
      _date(
        context,
        DateTime.fromMillisecondsSinceEpoch(medication.stoppedAtMs!),
      ),
    ],
  );

  String _date(BuildContext context, DateTime day) => DateFormat.yMMMd(
    Localizations.localeOf(context).toLanguageTag(),
  ).format(day);
}

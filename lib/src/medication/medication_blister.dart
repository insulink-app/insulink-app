import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/relative_day.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_dose_sheet.dart';
import 'package:insulink/src/medication/medication_pocket.dart';
import 'package:insulink/src/medication/medication_schedule.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// The last seven days as a blister pack: a column per day, a pocket per dose
/// from morning to evening, today on the right. A pocket opens its dose, so a
/// day that was not ticked off can still be put right.
class MedicationBlister extends StatelessWidget {
  const MedicationBlister({
    super.key,
    required this.schedule,
    required this.now,
  });

  final MedicationSchedule schedule;
  final DateTime now;

  static const _days = 7;

  @override
  Widget build(BuildContext context) {
    return InkPanel(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var back = _days - 1; back >= 0; back--)
            Expanded(
              child: _column(
                context,
                DateTime(now.year, now.month, now.day - back),
                today: back == 0,
              ),
            ),
        ],
      ),
    );
  }

  Widget _column(BuildContext context, DateTime day, {required bool today}) {
    final colors = context.ink;
    return Container(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      decoration: BoxDecoration(
        color: today ? colors.accentSoft : null,
        borderRadius: BorderRadius.circular(InkRadius.field),
      ),
      child: Column(
        children: [
          Text(
            Locales.string(context, 'date.weekday.${day.weekday}'),
            style: InkText.caption.copyWith(
              color: today ? colors.accentText : colors.muted,
              fontWeight: today ? FontWeight.w700 : null,
            ),
          ),
          for (final dose in schedule.dosesOn(day)) _pocket(context, dose),
        ],
      ),
    );
  }

  Widget _pocket(BuildContext context, MedicationDose dose) {
    final status = dose.statusAt(now);
    return Semantics(
      container: true,
      button: true,
      onTap: () => showMedicationDoseSheet(context, dose),
      label:
          '${RelativeDay(dose.day).label(context)}, ${dose.clock}, '
          '${dose.label}, '
          '${Locales.string(context, 'medication.status.${status.name}')}',
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => showMedicationDoseSheet(context, dose),
        radius: 22,
        child: SizedBox(
          height: InkSpace.minTouch,
          width: double.infinity,
          child: Center(child: MedicationPocket(status: status)),
        ),
      ),
    );
  }
}

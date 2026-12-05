import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/basal/basal_bar_chart.dart';
import 'package:insulink/src/profile/bolus/factor_schedule.dart';
import 'package:insulink/src/profile/bolus/factor_schedule_editor.dart';
import 'package:insulink/src/profile/bolus/factor_schedule_setting.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// A tappable summary of one bolus factor's time-of-day schedule: its label,
/// the value (or the range it spans over the day) and a preview of the 24
/// hours. Opens [FactorScheduleEditor] on tap.
class FactorScheduleCard extends StatelessWidget {
  const FactorScheduleCard({
    super.key,
    required this.labelKey,
    required this.valueKey,
    required this.setting,
    required this.schedule,
    required this.onSave,
  });

  final String labelKey;
  final String valueKey;
  final FactorScheduleSetting setting;
  final FactorSchedule schedule;
  final ValueChanged<FactorSchedule> onSave;

  void _openEditor(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FactorScheduleEditor(
          labelKey: labelKey,
          valueKey: valueKey,
          setting: setting,
          schedule: schedule,
          onSave: onSave,
        ),
      ),
    );
  }

  /// The one value of a flat schedule, or the lowest and highest of one that
  /// changes over the day.
  String _valueText(BuildContext context) {
    final number = schedule.isFlat
        ? '${schedule.lowest}'
        : Locales.string(
            context,
            'profile.bolus.schedule.range',
            params: ['${schedule.lowest}', '${schedule.highest}'],
          );
    return Locales.string(context, valueKey, params: [number]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openEditor(context),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(context, theme),
              const SizedBox(height: 10),
              BasalBarChart(
                rates: [for (final value in schedule.values) value.toDouble()],
                minValue: setting.lowest.toDouble(),
                maxValue: setting.highest.toDouble(),
                height: 50,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: LocaleText(
            labelKey,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          _valueText(context),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
        ),
        Icon(
          PhosphorIconsBold.caretRight,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:insulink/src/base/segmented_toggle.dart';
import 'package:insulink/src/base/stepper_pill.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/pump/split_bolus_change.dart';
import 'package:insulink/src/sport/sport_format.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:intl/intl.dart';

/// The controls of the change sheet: the amount still to come, the spread,
/// and what that makes of the rest if applied now. Says so when the amount is
/// above what was confirmed.
class SplitBolusChangeForm extends StatelessWidget {
  const SplitBolusChangeForm({
    super.key,
    required this.change,
    required this.onChanged,
  });

  final SplitBolusChange change;
  final ValueChanged<SplitBolusChange> onChanged;

  @override
  Widget build(BuildContext context) {
    final muted = InkText.label.copyWith(color: context.ink.muted);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _amountRow(context),
        LocaleText('pump.split_bolus.change.over', style: muted),
        _overToggle(context),
        Text(_summary(context), style: muted),
        if (change.raises)
          LocaleText('pump.split_bolus.change.raises', style: muted),
      ],
    );
  }

  Widget _amountRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: LocaleText(
            'pump.split_bolus.change.amount',
            style: InkText.rowTitle,
          ),
        ),
        StepperPill(
          value: Locales.string(
            context,
            'pump.split_bolus.change.units',
            params: [sportDecimal(change.units, 2)],
          ),
          onMinus: change.less == null ? null : () => onChanged(change.less!),
          onPlus: change.more == null ? null : () => onChanged(change.more!),
          minusLabelKey: 'pump.split_bolus.change.less',
          plusLabelKey: 'pump.split_bolus.change.more',
        ),
      ],
    );
  }

  Widget _overToggle(BuildContext context) {
    return SegmentedToggle<int>(
      semanticsLabel: Locales.string(context, 'pump.split_bolus.change.over'),
      selected: change.overMinutes,
      onChanged: (minutes) => onChanged(change.over(minutes)),
      options: [
        for (final minutes in SplitBolusChange.overMinuteOptions)
          (
            value: minutes,
            label: Locales.string(
              context,
              'injection.split.minutes',
              params: ['$minutes'],
            ),
          ),
      ],
    );
  }

  /// When the changed rest would start and end if applied now.
  String _summary(BuildContext context) {
    final changed = change.planFrom(DateTime.now());
    final time = DateFormat('HH:mm');
    return Locales.string(
      context,
      'pump.split_bolus.change.summary',
      params: [
        sportDecimal(change.units, 2),
        time.format(changed.parts.first.at),
        time.format(changed.endsAt),
      ],
    );
  }
}

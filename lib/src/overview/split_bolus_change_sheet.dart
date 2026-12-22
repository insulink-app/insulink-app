import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_sheet.dart';
import 'package:insulink/src/base/segmented_toggle.dart';
import 'package:insulink/src/base/stepper_pill.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/security/profile_security_state.dart';
import 'package:insulink/src/pump/pod_controller.dart';
import 'package:insulink/src/pump/split_bolus.dart';
import 'package:insulink/src/pump/split_bolus_change.dart';
import 'package:insulink/src/sport/sport_format.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:insulink/src/theme/status_colors.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// Opens the sheet that changes the rest of the running split bolus [plan].
void openSplitBolusChangeSheet(BuildContext context, SplitBolusPlan plan) {
  final maxBolus = context.read<ProfileBolusState>().maxBolus;
  showInkSheet<void>(
    context: context,
    builder: (_) => SplitBolusChangeSheet(
      start: SplitBolusChange.of(
        plan,
        now: DateTime.now(),
        maxBolusUnits: maxBolus,
      ),
    ),
  );
}

/// Changes what a running split bolus still gives: the amount on the pod's
/// pulse grid and the time it is spread over, with the new first and last part
/// shown before anything is written.
///
/// Raising the amount is new insulin and passes the bolus gate
/// ([GuardedAction.bolus]). A change the service has overtaken is refused and
/// says so ([SplitBolusChange.applyTo]).
class SplitBolusChangeSheet extends StatefulWidget {
  const SplitBolusChangeSheet({super.key, required this.start});

  final SplitBolusChange start;

  @override
  State<SplitBolusChangeSheet> createState() => _SplitBolusChangeSheetState();
}

class _SplitBolusChangeSheetState extends State<SplitBolusChangeSheet> {
  late SplitBolusChange _change = widget.start;

  /// Why the last attempt did not go through, or null. Stays on screen until
  /// the user changes something or tries again.
  String? _refusedKey;

  bool _applying = false;

  void _set(SplitBolusChange? change) {
    if (change == null) {
      return;
    }
    setState(() {
      _change = change;
      _refusedKey = null;
    });
  }

  Future<void> _apply() async {
    final controller = context.read<PodController>();
    final navigator = Navigator.of(context);
    final reason = Locales.string(context, 'injection.confirm.reason');
    setState(() => _applying = true);
    final refusedKey = await _refusal(controller, reason);
    if (!mounted) {
      return;
    }
    if (refusedKey == null) {
      controller.notifyRunningBolusChanged();
      navigator.pop();
      return;
    }
    setState(() {
      _applying = false;
      _refusedKey = refusedKey;
    });
  }

  /// Asks for the bolus confirmation when the amount went up, then writes the
  /// change. Returns the message for what stopped it, or null once written.
  Future<String?> _refusal(PodController controller, String reason) async {
    final confirmed =
        !_change.raises ||
        await ProfileSecurityState().confirm(GuardedAction.bolus, reason);
    if (!confirmed) {
      return 'injection.confirm.failed';
    }
    final applied = await _change.applyTo(
      controller.store,
      now: DateTime.now(),
    );
    return applied ? null : 'pump.split_bolus.change.moved_on';
  }

  @override
  Widget build(BuildContext context) {
    final muted = InkText.label.copyWith(color: context.ink.muted);
    return InkSheet(
      titleKey: 'pump.split_bolus.change.title',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          LocaleText('pump.split_bolus.change.body', style: muted),
          _amountRow(context),
          LocaleText('pump.split_bolus.change.over', style: muted),
          _overToggle(context),
          Text(_summary(context), style: muted),
          if (_change.raises)
            LocaleText('pump.split_bolus.change.raises', style: muted),
          if (_refusedKey != null)
            LocaleText(
              _refusedKey!,
              style: InkText.label.copyWith(color: context.danger),
            ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _applying ? null : _apply,
            child: LocaleText('pump.split_bolus.change.apply'),
          ),
        ],
      ),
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
            params: [sportDecimal(_change.units, 2)],
          ),
          onMinus: _change.less == null ? null : () => _set(_change.less),
          onPlus: _change.more == null ? null : () => _set(_change.more),
          minusLabelKey: 'pump.split_bolus.change.less',
          plusLabelKey: 'pump.split_bolus.change.more',
        ),
      ],
    );
  }

  Widget _overToggle(BuildContext context) {
    return SegmentedToggle<int>(
      semanticsLabel: Locales.string(context, 'pump.split_bolus.change.over'),
      selected: _change.overMinutes,
      onChanged: (minutes) => _set(_change.over(minutes)),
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
    final changed = _change.planFrom(DateTime.now());
    final time = DateFormat('HH:mm');
    return Locales.string(
      context,
      'pump.split_bolus.change.summary',
      params: [
        sportDecimal(_change.units, 2),
        time.format(changed.parts.first.at),
        time.format(changed.endsAt),
      ],
    );
  }
}

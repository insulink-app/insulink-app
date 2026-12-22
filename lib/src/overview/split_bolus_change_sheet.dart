import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_sheet.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/overview/split_bolus_change_form.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/security/profile_security_state.dart';
import 'package:insulink/src/pump/pod_controller.dart';
import 'package:insulink/src/pump/pod_store.dart';
import 'package:insulink/src/pump/split_bolus.dart';
import 'package:insulink/src/pump/split_bolus_change.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:insulink/src/theme/status_colors.dart';
import 'package:provider/provider.dart';

/// Opens the sheet that changes the rest of the running split bolus. The plan
/// is read from the store afresh: the service works it off in its own isolate,
/// and the copy the overview drew its card from may be a part behind. Opens
/// nothing when the plan has ended meanwhile.
Future<void> openSplitBolusChangeSheet(BuildContext context) async {
  final controller = context.read<PodController>();
  final maxBolus = context.read<ProfileBolusState>().maxBolus;
  await controller.store.reload();
  final plan = controller.store.splitBolus;
  controller.notifyRunningBolusChanged();
  if (plan == null || !context.mounted) {
    return;
  }
  await showInkSheet<void>(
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

  static const _movedOnKey = 'pump.split_bolus.change.moved_on';

  void _set(SplitBolusChange change) {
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
    controller.notifyRunningBolusChanged();
    final current = controller.store.splitBolus;
    if (refusedKey == null || current == null) {
      navigator.pop();
      return;
    }
    setState(() {
      _applying = false;
      _refusedKey = refusedKey;
      _change = _afterRefusal(refusedKey, current);
    });
  }

  /// What the sheet shows after a refusal. A change the plan overtook starts
  /// again from [current], the plan as stored now, so the next attempt is
  /// made on the real rest; a declined confirmation keeps what was set.
  SplitBolusChange _afterRefusal(String refusedKey, SplitBolusPlan current) =>
      refusedKey == _movedOnKey
      ? _change.restartedFrom(current, now: DateTime.now())
      : _change;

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
    return applied ? null : _movedOnKey;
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
          SplitBolusChangeForm(change: _change, onChanged: _set),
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
}

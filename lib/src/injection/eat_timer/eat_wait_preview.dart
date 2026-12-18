import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../localization/locales.dart';
import '../../profile/glucose/profile_glucose_state.dart';
import '../../pump/loop/loop_glucose.dart';
import '../../theme/insulink_theme.dart';
import 'eat_timer_settings.dart';
import 'eat_wait.dart';

/// On the bolus page, before the dose goes out: how long the eat timer will
/// ask to wait after it (`docs/EAT_TIMER.md`). Same [EatWait] rule the timer
/// starts with, so the number shown is the number that will count down.
///
/// [applies] is false wherever the timer would not start: a pre-bolus, a
/// split, no dose.
class EatWaitPreview extends StatefulWidget {
  const EatWaitPreview({
    super.key,
    required this.carbs,
    required this.fat,
    required this.applies,
    required this.readGlucose,
  });

  final double carbs;
  final double fat;
  final bool applies;
  final LoopGlucose Function() readGlucose;

  @override
  State<EatWaitPreview> createState() => _EatWaitPreviewState();
}

class _EatWaitPreviewState extends State<EatWaitPreview> {
  EatWait? _rule;

  @override
  void initState() {
    super.initState();
    _loadRule();
  }

  /// The rule only while the eat timer is switched on.
  Future<void> _loadRule() async {
    if (!await EatTimerSettings.enabled.load()) {
      return;
    }
    final rule = EatWait(
      lowMgdl: (await ProfileGlucoseState.loadThresholds()).low,
      longest: Duration(minutes: await EatTimerSettings.longestWait.load()),
    );
    if (mounted) {
      setState(() => _rule = rule);
    }
  }

  Duration get _wait {
    final rule = _rule;
    if (rule == null || !widget.applies || widget.carbs < EatWait.minCarbs) {
      return Duration.zero;
    }
    return rule.forMeal(
      widget.readGlucose(),
      carbs: widget.carbs,
      fat: widget.fat,
    );
  }

  @override
  Widget build(BuildContext context) {
    final minutes = _wait.inMinutes;
    if (minutes <= 0) {
      return const SizedBox.shrink();
    }
    final ink = context.ink;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ink.accentSoft,
        borderRadius: BorderRadius.circular(InkRadius.panel),
      ),
      child: Row(
        spacing: 10,
        children: [
          Icon(PhosphorIconsFill.forkKnife, size: 18, color: ink.accentText),
          Expanded(
            child: Text(
              Locales.string(
                context,
                'injection.eat_wait',
                params: ['$minutes'],
              ),
              style: InkText.row.copyWith(color: ink.accentText),
            ),
          ),
        ],
      ),
    );
  }
}

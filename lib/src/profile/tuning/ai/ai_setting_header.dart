import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/profile/basal/profile_basal_state.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/tuning/ai/ai_profile_bars.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_adopter.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_check.dart';
import 'package:provider/provider.dart';

/// The top of one setting's panel: its name and, for an hourly profile (basal,
/// carb ratio, correction factor), a 24 hour chart with today's profile behind
/// every suggestion for it. The suggestions follow in the same panel with a
/// button each, so the chart is drawn once from the profile as it was asked
/// about and does not shift while they are taken.
class AiSettingHeader extends StatefulWidget {
  const AiSettingHeader({
    super.key,
    required this.setting,
    required this.suggestions,
  });

  final String setting;
  final List<CheckedAiSuggestion> suggestions;

  @override
  State<AiSettingHeader> createState() => _AiSettingHeaderState();
}

class _AiSettingHeaderState extends State<AiSettingHeader> {
  late final AiSuggestionAdopter _adopter = AiSuggestionAdopter(
    bolus: context.read<ProfileBolusState>(),
    basal: context.read<ProfileBasalState>(),
  );
  late final bool _hourly = AiSuggestionAdopter.hourly.contains(widget.setting);
  late final List<double> _before = _hourly
      ? _adopter.hourlyNow(widget.setting)
      : const [];
  late final List<double> _after = _hourly
      ? _adopter.hourlyAfter(widget.setting, widget.suggestions)
      : const [];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LocaleText(
            'profile.suggestions.ai.setting.${widget.setting}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          if (_hourly) ...[
            const SizedBox(height: 10),
            AiProfileBars(before: _before, after: _after),
          ],
        ],
      ),
    );
  }
}

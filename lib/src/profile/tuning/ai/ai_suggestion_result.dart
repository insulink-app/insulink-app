import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/profile/tuning/ai/ai_hint_row.dart';
import 'package:insulink/src/profile/tuning/ai/ai_setting_header.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_adopter.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/profile/basal/profile_basal_state.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_check.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_client.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_tile.dart';
import 'package:provider/provider.dart';

/// The model's answer under the button: its summary and one advisory card per
/// suggestion, or the reason there is no answer.
class AiSuggestionResult extends StatelessWidget {
  const AiSuggestionResult({super.key, required this.outcome});

  final AiSuggestionOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final reply = outcome.reply;
    if (reply == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: LocaleText(
          (outcome.failure ?? AiSuggestionFailure.unavailable).messageKey,
          style: muted,
        ),
      );
    }
    final check = AiSuggestionCheck(
      bolus: context.read<ProfileBolusState>(),
      basal: context.read<ProfileBasalState>(),
    );
    final adopter = AiSuggestionAdopter(
      bolus: context.read<ProfileBolusState>(),
      basal: context.read<ProfileBasalState>(),
    );
    final checked = reply.suggestions.map(check.check).toList();
    final proposals = checked.where(adopter.canAdopt).toList();
    final hints = checked.where((one) => !adopter.canAdopt(one)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (reply.summary.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 12),
            child: Text(
              reply.summary,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
        if (proposals.isNotEmpty)
          _label('profile.suggestions.ai.proposals', muted),
        for (final setting in AiSuggestionAdopter.adoptable)
          ?_settingPanel(setting, proposals),
        if (hints.isNotEmpty) ...[
          _label('profile.suggestions.ai.hints', muted),
          for (final checked in hints)
            AiHintRow(suggestion: checked.suggestion),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: LocaleText('profile.suggestions.ai.disclaimer', style: muted),
        ),
      ],
    );
  }

  /// A small heading over the suggestions that can be taken over and over
  /// the notes that cannot, so the two never look alike.
  Widget _label(String key, TextStyle muted) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: LocaleText(
      key,
      style: muted.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
    ),
  );

  /// One panel per setting: its name and chart, then every suggestion for it
  /// with its own button. Null when the answer has none for [setting].
  Widget? _settingPanel(String setting, List<CheckedAiSuggestion> proposals) {
    final mine = [
      for (final one in proposals)
        if (one.suggestion.setting == setting) one,
    ];
    if (mine.isEmpty) {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkPanel.list(
        rows: [
          AiSettingHeader(setting: setting, suggestions: mine),
          for (final checked in mine)
            AiSuggestionTile(
              checked: checked,
              decisionId: outcome.reply?.decisionId,
            ),
        ],
      ),
    );
  }
}

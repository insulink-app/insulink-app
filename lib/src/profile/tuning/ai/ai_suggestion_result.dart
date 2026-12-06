import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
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
        if (reply.suggestions.isNotEmpty)
          InkPanel.list(
            rows: [
              for (final suggestion in reply.suggestions)
                AiSuggestionTile(checked: check.check(suggestion)),
            ],
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: LocaleText('profile.suggestions.ai.disclaimer', style: muted),
        ),
      ],
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:insulink/src/ai/ai_decision_report.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/profile/basal/profile_basal_state.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_adopter.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_check.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_editor.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_reply.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_values.dart';
import 'package:insulink/src/profile/tuning/day_block.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

/// One AI suggestion that can be taken over: what it is about, the change as a
/// large before and after under the stretch of the day it is about, the model's reason in small print, and its own
/// adopt button. Notes without a number are [AiHintRow]s instead.
class AiSuggestionTile extends StatefulWidget {
  const AiSuggestionTile({super.key, required this.checked, this.decisionId});

  final CheckedAiSuggestion checked;

  /// The review's row in the account's log of AI judgements, told when this
  /// suggestion is adopted.
  final String? decisionId;

  @override
  State<AiSuggestionTile> createState() => _AiSuggestionTileState();
}

class _AiSuggestionTileState extends State<AiSuggestionTile> {
  bool _adopted = false;

  AiSuggestion get _suggestion => widget.checked.suggestion;

  Future<void> _adopt() async {
    await _adopter(context).adopt(widget.checked);
    unawaited(_adoption?.send());
    if (mounted) {
      setState(() => _adopted = true);
    }
  }

  /// What was adopted, for the log: the value written, which is the model's
  /// own unless the check held it back ([AiSuggestionCheck.maxChange]).
  AiDecisionReport? get _adoption => switch (widget.decisionId) {
    final decisionId? => AiDecisionReport(
      decisionId: decisionId,
      outcome: widget.checked.proposed == _suggestion.proposed
          ? AiDecisionOutcome.accepted
          : AiDecisionOutcome.changed,
      values: {
        'setting': _suggestion.setting,
        'block': _suggestion.block,
        'adopted': widget.checked.proposed,
        'proposed': _suggestion.proposed,
      },
    ),
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title(scheme),
          if (widget.checked.current.isNotEmpty)
            AiSuggestionValues(checked: widget.checked),
          if (widget.checked.noteKey case final note?)
            LocaleText(
              note,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          const SizedBox(height: 6),
          Text(
            _suggestion.reason,
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: scheme.onSurfaceVariant,
            ),
          ),
          _actions(context),
        ],
      ),
    );
  }

  /// The stretch of the day it is about; the setting's name is the panel's
  /// header ([AiSettingHeader]).
  Widget _title(ColorScheme scheme) {
    final block = _suggestion.block;
    return LocaleText(
      block != null && _isPeriod(block)
          ? 'profile.tuning.period.$block'
          : 'profile.suggestions.ai.whole_day',
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    );
  }

  Widget _actions(BuildContext context) {
    final editor = AiSuggestionEditor(_suggestion.setting);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        children: [
          if (editor.isEditable)
            TextButton(
              onPressed: () => editor.open(context),
              child: const LocaleText('profile.suggestions.ai.open_editor'),
            ),
          _adoptButton(),
        ],
      ),
    );
  }

  Widget _adoptButton() {
    if (_adopted) {
      return FilledButton.icon(
        onPressed: null,
        icon: const Icon(PhosphorIconsBold.check, size: 16),
        label: const LocaleText('profile.suggestions.ai.adopted'),
      );
    }
    return FilledButton(
      onPressed: _adopt,
      child: const LocaleText('profile.suggestions.ai.adopt'),
    );
  }

  AiSuggestionAdopter _adopter(BuildContext context) => AiSuggestionAdopter(
    bolus: context.read<ProfileBolusState>(),
    basal: context.read<ProfileBasalState>(),
  );

  bool _isPeriod(String block) =>
      DayBlock.values.any((period) => period.name == block);
}

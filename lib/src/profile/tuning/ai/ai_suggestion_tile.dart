import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_editor.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_check.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_reply.dart';
import 'package:insulink/src/profile/tuning/day_block.dart';
import 'package:insulink/src/theme/brand_tints.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// One AI suggestion as an advisory card: what it is about, the value in use
/// against the proposed one, the model's reason, and a way into the matching
/// editor. Nothing here changes a setting.
class AiSuggestionTile extends StatelessWidget {
  const AiSuggestionTile({super.key, required this.checked});

  final CheckedAiSuggestion checked;

  AiSuggestion get suggestion => checked.suggestion;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final editor = AiSuggestionEditor(suggestion.setting);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: scheme.tintPanel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title(scheme),
          if (checked.current.isNotEmpty) _values(scheme),
          if (checked.noteKey case final note?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: LocaleText(
                note,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 6),
          Text(suggestion.reason, style: const TextStyle(fontSize: 13)),
          if (editor.isEditable)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => editor.open(context),
                icon: const Icon(PhosphorIconsBold.pencilSimple, size: 16),
                label: const LocaleText('profile.suggestions.ai.open_editor'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _title(ColorScheme scheme) {
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        LocaleText(
          'profile.suggestions.ai.setting.${_known(suggestion.setting)}',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        if (suggestion.block case final block? when _isPeriod(block))
          LocaleText(
            'profile.tuning.period.$block',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
      ],
    );
  }

  Widget _values(ColorScheme scheme) {
    final muted = TextStyle(fontSize: 13, color: scheme.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Text(checked.current, style: muted),
          if (checked.proposed case final proposed?) ...[
            const SizedBox(width: 6),
            Icon(
              PhosphorIconsBold.arrowRight,
              size: 13,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              proposed,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: scheme.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  bool _isPeriod(String block) =>
      DayBlock.values.any((period) => period.name == block);

  String _known(String setting) =>
      AiSuggestionEditor.editable.contains(setting) ? setting : 'other';
}

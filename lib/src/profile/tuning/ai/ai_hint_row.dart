import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_editor.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_reply.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// An AI note with no number to take over: a quiet line with a lightbulb, no
/// panel and no adopt button, so it never reads as a suggestion. Opens the
/// setting's editor where there is one.
class AiHintRow extends StatelessWidget {
  const AiHintRow({super.key, required this.suggestion});

  final AiSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final muted = context.ink.muted;
    final editor = AiSuggestionEditor(suggestion.setting);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(PhosphorIconsRegular.lightbulb, size: 16, color: muted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_known)
                  LocaleText(
                    'profile.suggestions.ai.setting.${suggestion.setting}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                Text(
                  suggestion.reason,
                  style: TextStyle(fontSize: 13, height: 1.4, color: muted),
                ),
                if (editor.isEditable)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => editor.open(context),
                    child: const LocaleText(
                      'profile.suggestions.ai.open_editor',
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A general remark has no setting worth naming above it.
  bool get _known => AiSuggestionEditor.editable.contains(suggestion.setting);
}

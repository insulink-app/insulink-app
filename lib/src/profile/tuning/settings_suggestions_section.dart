import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestions_card.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// The settings suggestions page: only the AI review. The computed bolus and
/// basal suggestions live on their own feature pages.
class SettingsSuggestionsSection extends StatelessWidget {
  const SettingsSuggestionsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(InkSpace.panelPadding),
          decoration: BoxDecoration(
            color: context.ink.panel,
            borderRadius: BorderRadius.circular(InkRadius.panel),
            border: Border.all(color: context.ink.accentSoft, width: 1.5),
          ),
          child: const AiSuggestionsCard(),
        ),
        const SizedBox(height: 14),
        LocaleText(
          'profile.suggestions.advisory',
          textAlign: TextAlign.center,
          style: InkText.label.copyWith(color: context.ink.muted),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/profile/basal/profile_basal_selection.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestions_card.dart';
import 'package:insulink/src/profile/tuning/basal_tuning_card.dart';
import 'package:insulink/src/profile/tuning/factor_tuning_card.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// Every settings suggestion on one page, checkable any time: the bolus
/// factors per stretch of the day, and the basal profile per hour. The weekly
/// review links here with [runOnOpen], which runs the read-only factor check at
/// once; the basal check writes a profile, so it stays a tap.
///
/// The basal profiles are listed above their check because the check answers
/// by adding one to that list.
class SettingsSuggestionsSection extends StatelessWidget {
  const SettingsSuggestionsSection({super.key, this.runOnOpen = false});

  final bool runOnOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _muted(context, 'profile.suggestions.advisory'),
        const SizedBox(height: InkSpace.sectionGap),
        _heading('profile.bolus'),
        FactorTuningCard(runOnOpen: runOnOpen),
        const SizedBox(height: InkSpace.sectionGap),
        _heading('profile.basal'),
        const ProfileBasalSelection(),
        const SizedBox(height: 16),
        const BasalTuningCard(),
        const SizedBox(height: InkSpace.sectionGap),
        _heading('profile.suggestions.ai._'),
        _aiPanel(context),
      ],
    );
  }

  /// The AI answer is a different kind of evidence from the measured
  /// suggestions above, so it sits in a panel of its own, set apart by an
  /// accent outline rather than by colour fill.
  Widget _aiPanel(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(InkSpace.panelPadding),
      decoration: BoxDecoration(
        color: context.ink.panel,
        borderRadius: BorderRadius.circular(InkRadius.panel),
        border: Border.all(color: context.ink.accentSoft, width: 1.5),
      ),
      child: const AiSuggestionsCard(),
    );
  }

  Widget _heading(String key) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LocaleText(
        key,
        style: InkText.section,
      ),
    );
  }

  Widget _muted(BuildContext context, String key) {
    return LocaleText(
      key,
      style: InkText.label.copyWith(color: context.ink.muted),
    );
  }
}

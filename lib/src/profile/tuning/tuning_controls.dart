import 'package:flutter/material.dart';
import 'package:insulink/src/base/info_button.dart';
import 'package:insulink/src/base/action_buttons.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// The generate button, shared by both suggestions.
///
/// Generated on demand rather than on a schedule: the person asking has a reason
/// to ask, and a proposal that appears by itself is one nobody reads.
///
/// There is no period picker: every suggestion reads all the history the
/// archive holds ([TuningSources]). A length to choose is a decision the user
/// has no basis for making, and more dose windows and hours only steady the fit.
class TuningControls extends StatelessWidget {
  const TuningControls({
    super.key,
    required this.titleKey,
    required this.descriptionKey,
    required this.onGenerate,
  });

  /// What the suggestion is called, the title of its explanation sheet.
  final String titleKey;

  /// How the suggestion is worked out, behind the [InfoButton] beside the
  /// button rather than above it.
  final String descriptionKey;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 4,
      children: [
        Expanded(
          child: SecondaryActionButton(
            labelKey: 'profile.tuning.generate',
            icon: PhosphorIconsBold.trendUp,
            onPressed: onGenerate,
          ),
        ),
        InfoButton(titleKey: titleKey, bodyKey: descriptionKey),
      ],
    );
  }
}

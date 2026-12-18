import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../base/segmented_toggle.dart';
import '../../localization/locales.dart';
import '../../theme/accent_colors.dart';
import '../../theme/insulink_theme.dart';

/// What a bolus on the calculator is for: the meal typed in (or a correction
/// without carbs), or a pre-bolus the next meal takes off
/// (`docs/PRE_BOLUS.md`). Folds in and out with [offered], without motion when
/// the system asks for none.
class PreBolusMarkSwitch extends StatelessWidget {
  const PreBolusMarkSwitch({
    super.key,
    required this.offered,
    required this.marked,
    required this.forMeal,
    required this.onChanged,
  });

  final bool offered;
  final bool marked;

  /// Carbs are typed in: the other choice is the meal, not a correction.
  final bool forMeal;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: offered
          ? _content(context)
          : const SizedBox(width: double.infinity),
    );
  }

  Widget _content(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedToggle<bool>(
            semanticsLabel: Locales.string(context, 'injection.purpose._'),
            options: [
              (
                value: false,
                label: Locales.string(
                  context,
                  forMeal
                      ? 'injection.purpose.meal'
                      : 'injection.purpose.correction',
                ),
              ),
              (
                value: true,
                label: Locales.string(context, 'injection.purpose.pre_bolus'),
              ),
            ],
            selected: marked,
            onChanged: onChanged,
          ),
          if (marked) _note(context),
        ],
      ),
    );
  }

  /// Says where the dose goes, in the accent: it is what the choice did.
  Widget _note(BuildContext context) {
    final accent = context.accent;
    return Padding(
      padding: const EdgeInsets.only(top: 12, left: 4),
      child: Row(
        spacing: 8,
        children: [
          Icon(PhosphorIconsBold.forkKnife, size: 16, color: accent),
          Expanded(
            child: Text(
              Locales.string(
                context,
                forMeal
                    ? 'injection.purpose.pre_bolus_meal_note'
                    : 'injection.purpose.pre_bolus_note',
              ),
              style: InkText.label.copyWith(color: accent),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:insulink/src/injection/photo_absorption.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// The last row under the photo's foods: how fast the model reckons the meal
/// reaches the blood and what it would do with the bolus for that, in one
/// line, with its reason in the muted tone below. Two lines like the meal
/// memory note, behind the list's own divider, so it reads as the list's
/// conclusion and not as another food.
class PhotoAbsorptionNote extends StatelessWidget {
  const PhotoAbsorptionNote({super.key, required this.absorption});

  final PhotoAbsorption absorption;

  @override
  Widget build(BuildContext context) {
    final colors = context.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(height: 1, color: colors.border),
        const SizedBox(height: 12),
        Text(_verdict(context), style: InkText.label),
        if (absorption.reason.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            absorption.reason,
            style: InkText.label.copyWith(color: colors.muted),
          ),
        ],
      ],
    );
  }

  /// The speed with what follows from it. Only a slow meal carries a split.
  String _verdict(BuildContext context) {
    final split = absorption.split;
    if (split == null) {
      return Locales.string(
        context,
        'injection.absorption.${absorption.speed.name}',
      );
    }
    return Locales.string(
      context,
      'injection.absorption.slow_split',
      params: ['${split.nowPercent}', '${split.overMinutes}'],
    );
  }
}

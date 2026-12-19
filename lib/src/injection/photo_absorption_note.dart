import 'package:flutter/material.dart';
import 'package:insulink/src/injection/photo_absorption.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// Under the photo's foods: how fast the model reckons the meal reaches the
/// blood, what it would do with the bolus for that, and its reason, so the
/// suggestion the split controls start from can be checked, not just taken.
class PhotoAbsorptionNote extends StatelessWidget {
  const PhotoAbsorptionNote({super.key, required this.absorption});

  final PhotoAbsorption absorption;

  @override
  Widget build(BuildContext context) {
    final muted = InkText.label.copyWith(color: context.ink.muted);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 2,
        children: [
          Text(
            Locales.string(
              context,
              'injection.absorption.${absorption.speed.name}',
            ),
            style: InkText.label,
          ),
          Text(_suggestion(context), style: muted),
          if (absorption.reason.isNotEmpty)
            Text(absorption.reason, style: muted),
        ],
      ),
    );
  }

  String _suggestion(BuildContext context) {
    final split = absorption.split;
    if (split == null) {
      return Locales.string(context, 'injection.absorption.whole');
    }
    return Locales.string(
      context,
      'injection.absorption.split',
      params: ['${split.nowPercent}', '${split.overMinutes}'],
    );
  }
}

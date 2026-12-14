import 'package:flutter/material.dart';
import 'package:insulink/src/base/action_buttons.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// What the AI features send where, and the one button that accepts it. Shown
/// until accepted ([AiConsent]), then never again.
class AiConsentPrompt extends StatelessWidget {
  const AiConsentPrompt({super.key, required this.onAccepted});

  final VoidCallback onAccepted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LocaleText(
          'ai_consent.privacy',
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        SecondaryActionButton(
          labelKey: 'ai_consent.accept',
          icon: PhosphorIconsBold.check,
          onPressed: onAccepted,
        ),
      ],
    );
  }
}

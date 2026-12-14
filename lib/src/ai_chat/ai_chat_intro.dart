import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/profile/tuning/ai/ai_consent_prompt.dart';

/// The head of the conversation: that the model can be wrong and the app is no
/// medical device, and until accepted what is sent where.
class AiChatIntro extends StatelessWidget {
  const AiChatIntro({
    super.key,
    required this.consent,
    required this.onAccepted,
  });

  final bool consent;
  final VoidCallback onAccepted;

  @override
  Widget build(BuildContext context) {
    return InkPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LocaleText(
            'ai_chat.disclaimer',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (!consent) ...[
            const SizedBox(height: 8),
            AiConsentPrompt(onAccepted: onAccepted),
          ],
        ],
      ),
    );
  }
}

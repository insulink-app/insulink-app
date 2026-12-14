import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/profile/profile_toggle_row.dart';

/// The head of the conversation: that the model can be wrong and the app is no
/// medical device, what is sent where, and the consent switch.
class AiChatIntro extends StatelessWidget {
  const AiChatIntro({
    super.key,
    required this.consent,
    required this.onConsentChanged,
  });

  final bool consent;

  /// Null while an answer is pending, which locks the switch.
  final ValueChanged<bool>? onConsentChanged;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return InkPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LocaleText('ai_chat.disclaimer', style: muted),
          const SizedBox(height: 8),
          LocaleText('ai_chat.privacy', style: muted),
          const SizedBox(height: 4),
          ProfileToggleRow(
            labelKey: 'ai_chat.consent',
            value: consent,
            onChanged: onConsentChanged,
          ),
        ],
      ),
    );
  }
}

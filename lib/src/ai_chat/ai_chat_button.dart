import 'package:flutter/material.dart';
import 'package:insulink/src/ai_chat/ai_chat_page.dart';
import 'package:insulink/src/base/header_icon_button.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Opens the AI chat about all values, from beside the analysis title.
class AiChatButton extends StatelessWidget {
  const AiChatButton({super.key});

  @override
  Widget build(BuildContext context) {
    return HeaderIconButton(
      icon: PhosphorIconsRegular.sparkle,
      labelKey: 'ai_chat.open',
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const AiChatPage())),
    );
  }
}

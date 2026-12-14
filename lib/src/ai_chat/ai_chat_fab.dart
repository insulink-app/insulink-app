import 'package:flutter/material.dart';
import 'package:insulink/src/ai_chat/ai_chat_page.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// The way into the AI chat about all values: a small, quiet button in the
/// bottom right corner of the settings page, in the panel colour rather than
/// the accent so it does not compete with the page.
class AiChatFab extends StatelessWidget {
  const AiChatFab({super.key});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.small(
      heroTag: 'ai_chat',
      tooltip: Locales.string(context, 'ai_chat.open'),
      backgroundColor: context.ink.panel,
      foregroundColor: context.ink.accent,
      elevation: 2,
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const AiChatPage())),
      child: const Icon(PhosphorIconsBold.sparkle, size: 20),
    );
  }
}

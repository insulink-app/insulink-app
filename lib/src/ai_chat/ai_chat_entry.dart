import 'package:flutter/material.dart';
import 'package:insulink/src/ai_chat/ai_chat_page.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/list_row.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// The way into the AI chat about all values: its own panel right under the
/// account on the settings page, where it is found without knowing where to
/// look.
class AiChatEntry extends StatelessWidget {
  const AiChatEntry({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: InkPanel.list(
        radius: InkRadius.tile,
        rows: [
          ListRow(
            icon: PhosphorIconsBold.sparkle,
            title: Locales.string(context, 'ai_chat.title'),
            subtitle: Locales.string(context, 'ai_chat.open'),
            trailing: Icon(
              PhosphorIconsBold.caretRight,
              size: 18,
              color: context.ink.muted,
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AiChatPage()),
            ),
          ),
        ],
      ),
    );
  }
}

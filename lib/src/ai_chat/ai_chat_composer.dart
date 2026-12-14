import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// The input at the foot of the chat: a growing text field and a send button,
/// both off while [enabled] is false (no consent yet, or an answer pending).
class AiChatComposer extends StatefulWidget {
  const AiChatComposer({
    super.key,
    required this.enabled,
    required this.onSend,
  });

  final bool enabled;
  final ValueChanged<String> onSend;

  @override
  State<AiChatComposer> createState() => _AiChatComposerState();
}

class _AiChatComposerState extends State<AiChatComposer> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Sends the trimmed text and clears the field; blank text sends nothing.
  void _send() {
    final text = _controller.text.trim();
    if (!widget.enabled || text.isEmpty) {
      return;
    }
    _controller.clear();
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                enabled: widget.enabled,
                minLines: 1,
                maxLines: 5,
                maxLength: 4000,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: Locales.string(context, 'ai_chat.hint'),
                  counterText: '',
                ),
              ),
            ),
            IconButton(
              tooltip: Locales.string(context, 'ai_chat.send'),
              onPressed: widget.enabled ? _send : null,
              icon: const Icon(PhosphorIconsBold.paperPlaneRight),
            ),
          ],
        ),
      ),
    );
  }
}

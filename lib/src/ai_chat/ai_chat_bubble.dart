import 'package:flutter/material.dart';
import 'package:insulink/src/ai_chat/ai_chat_client.dart';
import 'package:insulink/src/profile/tuning/ai/ai_reveal_text.dart';

/// One turn as a speech bubble: the user's questions on the right in the
/// accent colour, the model's answers on the left, selectable for copying.
/// The newest answer is written out word by word ([reveal]).
class AiChatBubble extends StatelessWidget {
  const AiChatBubble({super.key, required this.message, this.reveal = false});

  final AiChatMessage message;
  final bool reveal;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fromUser = message.fromUser;
    return Align(
      alignment: fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: fromUser
                ? scheme.primaryContainer
                : scheme.surfaceContainerHigh,
            borderRadius: _corners(fromUser),
          ),
          child: _text(scheme, fromUser),
        ),
      ),
    );
  }

  Widget _text(ColorScheme scheme, bool fromUser) {
    final style = TextStyle(
      fontSize: 14,
      height: 1.4,
      color: fromUser ? scheme.onPrimaryContainer : scheme.onSurface,
    );
    if (reveal) {
      return AiRevealText(text: message.text, style: style);
    }
    return SelectableText(message.text, style: style);
  }

  /// Rounded all round except the corner that points at the speaker.
  BorderRadius _corners(bool fromUser) {
    const round = Radius.circular(18);
    const tail = Radius.circular(4);
    return BorderRadius.only(
      topLeft: round,
      topRight: round,
      bottomLeft: fromUser ? round : tail,
      bottomRight: fromUser ? tail : round,
    );
  }
}

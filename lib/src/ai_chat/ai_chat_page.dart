import 'dart:async';

import 'package:flutter/material.dart';
import 'package:insulink/src/ai_chat/ai_chat_bubble.dart';
import 'package:insulink/src/ai_chat/ai_chat_client.dart';
import 'package:insulink/src/ai_chat/ai_chat_composer.dart';
import 'package:insulink/src/ai_chat/ai_chat_intro.dart';
import 'package:insulink/src/ai_chat/ai_chat_request.dart';
import 'package:insulink/src/ai_chat/ai_chat_waiting.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/profile/tuning/ai/ai_consent.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_client.dart';

/// A chat with the model about all of the user's values
/// (`docs/AI_DATA_CHAT.md`). Every question goes with the conversation so far
/// and a fresh data summary through the user's server to Anthropic, only after
/// the user agreed to that on this phone ([AiConsent]). The conversation
/// lives as long as this page and is stored nowhere.
class AiChatPage extends StatefulWidget {
  const AiChatPage({super.key, this.client = const HttpAiChatClient()});

  final AiChatClient client;

  @override
  State<AiChatPage> createState() => _AiChatPageState();
}

class _AiChatPageState extends State<AiChatPage> {
  final List<AiChatMessage> _messages = [];
  bool _consent = false;
  Completer<void>? _running;
  AiSuggestionFailure? _failure;

  @override
  void initState() {
    super.initState();
    const AiConsent().load().then((granted) {
      if (mounted) {
        setState(() => _consent = granted);
      }
    });
  }

  void _accept() {
    setState(() => _consent = true);
    const AiConsent().accept();
  }

  /// Adds the question, asks with the whole conversation and adds the answer,
  /// or shows why none came. A cancelled question stays in the conversation.
  /// The data is gathered only once the waiting animation has drawn its first
  /// frame: before, it held that frame back and the chat seemed to hang.
  Future<void> _send(String question) async {
    final running = Completer<void>();
    setState(() {
      _messages.add((fromUser: true, text: question));
      _running = running;
      _failure = null;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || running.isCompleted) {
      return;
    }
    final body = await AiChatRequest.of(context, List.of(_messages)).body();
    if (!mounted || running.isCompleted) {
      return;
    }
    final outcome = await widget.client.ask(
      context,
      body,
      abortTrigger: running.future,
    );
    if (!mounted || running.isCompleted) {
      return;
    }
    setState(() {
      _running = null;
      _failure = outcome.failure;
      if (outcome.answer case final answer?) {
        _messages.add((fromUser: false, text: answer));
      }
    });
  }

  void _cancel() {
    _running?.complete();
    setState(() => _running = null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        title: const LocaleText('ai_chat.title'),
      ),
      body: Column(
        children: [
          Expanded(child: _conversation()),
          AiChatComposer(enabled: _consent && _running == null, onSend: _send),
        ],
      ),
    );
  }

  /// Newest at the bottom: the list is reversed so it stays scrolled there.
  Widget _conversation() {
    final items = <Widget>[
      AiChatIntro(consent: _consent, onAccepted: _accept),
      const SizedBox(height: 12),
      for (final (index, message) in _messages.indexed)
        AiChatBubble(
          message: message,
          reveal: !message.fromUser && index == _messages.length - 1,
        ),
      ?_status(),
    ];
    return ListView(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      children: items.reversed.toList(),
    );
  }

  Widget? _status() {
    if (_running != null) {
      return AiChatWaiting(onCancel: _cancel);
    }
    if (_failure case final failure?) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: LocaleText(
          'ai_chat.error.${failure.name}',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      );
    }
    return null;
  }
}

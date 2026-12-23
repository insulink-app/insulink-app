import 'dart:isolate';

import 'package:flutter/widgets.dart';
import 'package:insulink/src/ai_chat/ai_chat_client.dart';
import 'package:insulink/src/ai_chat/ai_chat_context.dart';
import 'package:insulink/src/ai_chat/ai_chat_sources.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/basal/profile_basal_state.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/glucose/profile_glucose_state.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_request.dart';
import 'package:insulink/src/profile/tuning/tuning_sources.dart';
import 'package:provider/provider.dart';

/// The body of `POST /v1/ai/chat`: the conversation so far, ending in the new
/// question, and the data summary ([AiChatContext]), gathered fresh for every
/// question so an answer sees the latest readings.
class AiChatRequest {
  const AiChatRequest({
    required this.messages,
    required this.sources,
    required this.therapy,
  });

  /// Reads every source from the providers above [context], as copies that can
  /// go to a background isolate.
  factory AiChatRequest.of(
    BuildContext context,
    List<AiChatMessage> messages,
  ) => AiChatRequest(
    messages: messages,
    sources: AiChatSources.of(context),
    therapy: AiSuggestionRequest(
      sources: TuningSources.of(context),
      bolus: context.read<ProfileBolusState>(),
      basal: context.read<ProfileBasalState>(),
      glucose: context.read<ProfileGlucoseState>(),
      locale: Locales.lang,
    ).detached(),
  );

  final List<AiChatMessage> messages;
  final AiChatSources sources;
  final AiSuggestionRequest therapy;

  /// [toJson] on a background isolate: it reads the whole history, which on
  /// the UI thread would freeze the waiting animation.
  Future<Map<String, Object>> body() => Isolate.run(toJson);

  Map<String, Object> toJson() => {
    'locale': therapy.locale,
    'messages': [
      for (final message in messages)
        {'role': message.fromUser ? 'user' : 'assistant', 'text': message.text},
    ],
    'data': AiChatContext(
      sources: sources,
      therapy: therapy.toJson()..remove('locale'),
    ).toJson(),
  };
}

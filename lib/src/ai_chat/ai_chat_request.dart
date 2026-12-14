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
    required this.context,
    required this.locale,
  });

  /// Reads every source from the providers above [buildContext].
  factory AiChatRequest.of(
    BuildContext buildContext,
    List<AiChatMessage> messages,
  ) => AiChatRequest(
    messages: messages,
    locale: Locales.lang,
    context: AiChatContext(
      sources: AiChatSources.of(buildContext),
      therapy: AiSuggestionRequest(
        sources: TuningSources.of(buildContext),
        bolus: buildContext.read<ProfileBolusState>(),
        basal: buildContext.read<ProfileBasalState>(),
        glucose: buildContext.read<ProfileGlucoseState>(),
        locale: Locales.lang,
      ).toJson()..remove('locale'),
    ),
  );

  final List<AiChatMessage> messages;
  final AiChatContext context;
  final String locale;

  Map<String, Object> toJson() => {
    'locale': locale,
    'messages': [
      for (final message in messages)
        {'role': message.fromUser ? 'user' : 'assistant', 'text': message.text},
    ],
    'data': context.toJson(),
  };
}

import 'package:flutter/widgets.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_client.dart';
import 'package:insulink/src/request/request.dart';
import 'package:insulink/src/request/response_json.dart';

/// One turn of the conversation, as the request carries it.
typedef AiChatMessage = ({bool fromUser, String text});

/// Either the model's answer or why there is none, with the same failures as
/// the settings review.
typedef AiChatOutcome = ({String? answer, AiSuggestionFailure? failure});

/// Sends the conversation and the data to the server and reads the answer. An
/// interface so tests run against a fake instead of the network.
abstract class AiChatClient {
  const AiChatClient();

  Future<AiChatOutcome> ask(
    BuildContext? context,
    Map<String, Object> body, {
    required Future<void> abortTrigger,
  });
}

/// The real client: `POST /v1/ai/chat` (`docs/AI_DATA_CHAT.md`).
class HttpAiChatClient extends AiChatClient {
  const HttpAiChatClient();

  /// The api's error codes for this endpoint.
  static const _failures = {
    1800: AiSuggestionFailure.invalid,
    1801: AiSuggestionFailure.unavailable,
    1802: AiSuggestionFailure.limit,
  };

  @override
  Future<AiChatOutcome> ask(
    BuildContext? context,
    Map<String, Object> body, {
    required Future<void> abortTrigger,
  }) async {
    final response = await Request.post(
      url: '/ai/chat',
      body: body,
      timeout: HttpAiSuggestionClient.timeout,
      abortTrigger: abortTrigger,
    ).send(context);
    if (response == null) {
      return (answer: null, failure: AiSuggestionFailure.timeout);
    }
    final refused = _failures[response.apiErrorCode];
    final answer = response.jsonObject?['answer'];
    if (refused != null || answer is! String || !response.isApiSuccess) {
      return (
        answer: null,
        failure: refused ?? AiSuggestionFailure.unavailable,
      );
    }
    return (answer: answer, failure: null);
  }
}

import 'package:flutter/widgets.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_reply.dart';
import 'package:insulink/src/request/request.dart';
import 'package:insulink/src/request/response_json.dart';

/// Why asking for AI suggestions gave no answer, each with its own message.
enum AiSuggestionFailure {
  /// No reply in time, or no connection.
  timeout,

  /// The server's usage limit refused the request.
  limit,

  /// The server answered without suggestions (model unavailable, bad reply).
  unavailable;

  String get messageKey => 'profile.suggestions.ai.error.$name';
}

/// Either the reply or why there is none.
typedef AiSuggestionOutcome = ({
  AiSuggestionReply? reply,
  AiSuggestionFailure? failure,
});

/// Sends a request body to the server and reads the model's answer. An
/// interface so tests run against a fake instead of the network.
abstract class AiSuggestionClient {
  const AiSuggestionClient();

  Future<AiSuggestionOutcome> ask(
    BuildContext? context,
    Map<String, Object> body, {
    required Future<void> abortTrigger,
  });
}

/// The real client: `POST /v1/settings/ai_suggestions`.
class HttpAiSuggestionClient extends AiSuggestionClient {
  const HttpAiSuggestionClient();

  /// The model runs on the server for up to two minutes, like the meal photo
  /// estimate, plus the proxy's margin.
  static const timeout = Duration(seconds: 150);

  /// HTTP status of a refused request once the usage limit is reached.
  static const _tooManyRequests = 429;

  @override
  Future<AiSuggestionOutcome> ask(
    BuildContext? context,
    Map<String, Object> body, {
    required Future<void> abortTrigger,
  }) async {
    final response = await Request.post(
      url: '/settings/ai_suggestions',
      body: body,
      timeout: timeout,
      abortTrigger: abortTrigger,
    ).send(context);
    if (response == null) {
      return (reply: null, failure: AiSuggestionFailure.timeout);
    }
    if (response.statusCode == _tooManyRequests) {
      return (reply: null, failure: AiSuggestionFailure.limit);
    }
    final json = response.jsonObject;
    if (json == null || !response.isApiSuccess) {
      return (reply: null, failure: AiSuggestionFailure.unavailable);
    }
    return (reply: AiSuggestionReply.fromJson(json), failure: null);
  }
}

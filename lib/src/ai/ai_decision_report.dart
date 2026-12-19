import 'package:insulink/src/request/request.dart';

/// What became of one AI judgement, told to the account's log of them
/// (`insulink-api` `docs/AI_DECISIONS.md`).
///
/// A judgement can reach a dose, so the log has to hold not only what the
/// model said, which the server writes itself, but what the app did with it.
/// The server adds each report to the judgement's row; none replaces another.
class AiDecisionReport {
  const AiDecisionReport({
    required this.decisionId,
    required this.outcome,
    required this.values,
  });

  /// The id the server answered the judgement with; a photo's is its
  /// `photo_id`.
  final String decisionId;

  final AiDecisionOutcome outcome;

  /// The values actually used.
  final Map<String, Object?> values;

  Map<String, Object> get body => {
    'id': decisionId,
    'outcome': outcome.name,
    'applied': values,
  };

  /// Sends the report once.
  /// ponytail: a report made offline is lost, a stored queue if the log shows
  /// gaps. The dose itself still reaches the account with the meal.
  Future<void> send() =>
      Request.post(url: '/ai/decisions/outcome/', body: body).send(null);
}

/// Applied without the user choosing it, taken as proposed, taken with other
/// values, or not taken. The names are the api's.
enum AiDecisionOutcome { automatic, accepted, changed, discarded }

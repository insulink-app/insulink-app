import 'package:insulink/src/ai/ai_decision_report.dart';
import 'package:insulink/src/injection/photo_estimate.dart';
import 'package:insulink/src/injection/split_bolus_choice.dart';

/// What a confirmed meal did with its photo estimate, for the account's log
/// of AI judgements: the carbohydrates dosed for and the split carried out.
///
/// The outcome is about the split, the one thing the judgement can switch by
/// itself. With a split advised it reads automatic (on without the user
/// choosing it), accepted (switched on by hand with the model's shares),
/// changed (on with other shares) or discarded (left off). With none advised a
/// split the user switched on anyway is a change, and none is the judgement
/// taken. The carbohydrates travel as numbers next to the model's own, and
/// so do those counted in from a revised earlier meal ([revisionCarbs]) and
/// what became of every revision offered, the ones left out included
/// ([revisions]).
class PhotoDecision {
  const PhotoDecision({
    required this.estimate,
    required this.carbs,
    required this.split,
    required this.automatic,
    this.revisionCarbs = 0,
    this.revisions = const [],
  });

  final PhotoEstimate estimate;

  /// The carbohydrates the dose was sized for, after the user's corrections.
  final double carbs;

  /// The split as it is carried out.
  final SplitBolusChoice split;

  /// Whether that split is on because of the meal and not by the user.
  final bool automatic;

  /// Carbohydrates of earlier meals the user counted into this dose, negative
  /// when they took some off; 0 for none.
  final int revisionCarbs;

  /// Every revision of an earlier meal the estimate brought, counted in or
  /// not (`PhotoRevisions.report`); empty for none.
  final List<Map<String, Object>> revisions;

  AiDecisionOutcome get outcome {
    final advised = estimate.absorption?.split;
    if (advised == null) {
      return split.enabled
          ? AiDecisionOutcome.changed
          : AiDecisionOutcome.accepted;
    }
    if (!split.enabled) {
      return AiDecisionOutcome.discarded;
    }
    if (automatic) {
      return AiDecisionOutcome.automatic;
    }
    final same =
        split.nowPercent == advised.nowPercent &&
        split.overMinutes == advised.overMinutes;
    return same ? AiDecisionOutcome.accepted : AiDecisionOutcome.changed;
  }

  /// The report, or null for an estimate the server stored no photo for.
  AiDecisionReport? get report => switch (estimate.photoId) {
    final photoId? => AiDecisionReport(
      decisionId: photoId,
      outcome: outcome,
      values: {
        'carbs': carbs,
        'estimated_carbs': estimate.carbs,
        if (revisionCarbs != 0) 'revision_carbs': revisionCarbs,
        if (revisions.isNotEmpty) 'revisions': revisions,
        'split': split.enabled,
        if (split.enabled) 'now_percent': split.nowPercent,
        if (split.enabled) 'over_minutes': split.overMinutes,
      },
    ),
    null => null,
  };
}

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/ai/ai_decision_report.dart';
import 'package:insulink/src/injection/photo_absorption.dart';
import 'package:insulink/src/injection/photo_decision.dart';
import 'package:insulink/src/injection/photo_estimate.dart';
import 'package:insulink/src/injection/split_bolus_choice.dart';

void main() {
  const slow = PhotoAbsorption(
    speed: PhotoAbsorptionSpeed.slow,
    nowPercent: 50,
    overMinutes: 120,
  );
  const fast = PhotoAbsorption(
    speed: PhotoAbsorptionSpeed.fast,
    nowPercent: 100,
    overMinutes: 0,
  );

  PhotoDecision decision({
    PhotoAbsorption? absorption,
    SplitBolusChoice split = const SplitBolusChoice(),
    bool automatic = false,
    String? photoId = 'photo',
  }) => PhotoDecision(
    estimate: PhotoEstimate(
      name: 'Reis',
      grams: 300,
      carbs: 84,
      items: const [],
      photoId: photoId,
      absorption: absorption,
    ),
    carbs: 90,
    split: split,
    automatic: automatic,
  );

  const advised = SplitBolusChoice(
    enabled: true,
    nowPercent: 50,
    overMinutes: 120,
  );

  test('a split that switched itself on is reported as automatic', () {
    final report = decision(
      absorption: slow,
      split: advised,
      automatic: true,
    ).report!;

    expect(report.outcome, AiDecisionOutcome.automatic);
    expect(report.body['id'], 'photo');
    expect(report.body['outcome'], 'automatic');
    expect(report.values, {
      'carbs': 90.0,
      'estimated_carbs': 84.0,
      'split': true,
      'now_percent': 50,
      'over_minutes': 120,
    });
  });

  test('the advised split by hand is accepted, other shares are a change', () {
    expect(
      decision(absorption: slow, split: advised).outcome,
      AiDecisionOutcome.accepted,
    );
    expect(
      decision(
        absorption: slow,
        split: advised.copyWith(nowPercent: 75),
      ).outcome,
      AiDecisionOutcome.changed,
    );
  });

  test('an advised split left off is discarded', () {
    final report = decision(absorption: slow).report!;

    expect(report.outcome, AiDecisionOutcome.discarded);
    expect(report.values['split'], false);
    expect(report.values.containsKey('now_percent'), isFalse);
  });

  test('with no split advised, none is accepted and one is a change', () {
    expect(decision(absorption: fast).outcome, AiDecisionOutcome.accepted);
    expect(decision().outcome, AiDecisionOutcome.accepted);
    expect(
      decision(absorption: fast, split: advised).outcome,
      AiDecisionOutcome.changed,
    );
  });

  test('an estimate without a stored photo has nothing to report on', () {
    expect(decision(photoId: null).report, isNull);
  });
}

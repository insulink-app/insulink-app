import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/photo_absorption.dart';
import 'package:insulink/src/injection/photo_estimate.dart';
import 'package:insulink/src/injection/split_bolus_choice.dart';
import 'package:insulink/src/injection/split_suggestion.dart';

/// The photo's judgement decides how a bolus is timed, so it is read strictly:
/// only a slow meal with a share and a duration the controls offer suggests a
/// split, and a photographed meal no longer goes by its amount.
void main() {
  PhotoAbsorption? read(String speed, int nowPercent, int overMinutes) =>
      PhotoAbsorption.fromJson(<String, dynamic>{
        'speed': speed,
        'now_percent': nowPercent,
        'over_minutes': overMinutes,
        'reason': 'Reis und wenig Fett.',
      });

  const suggestion = SplitSuggestion(
    suggests: true,
    switchesOn: true,
    carbsLimit: 90,
    fatLimit: 30,
    split: SplitBolusChoice(enabled: true),
  );

  test('a slow meal suggests the split the model named', () {
    final split = read('slow', 75, 90)!.split!;

    expect(split.enabled, isTrue);
    expect((split.nowPercent, split.overMinutes), (75, 90));
  });

  test('a fast or medium meal suggests none, whatever stands next to it', () {
    expect(read('fast', 50, 60)!.split, isNull);
    expect(read('medium', 50, 60)!.split, isNull);
    expect(read('fast', 100, 0)!.reason, 'Reis und wenig Fett.');
  });

  test('a share or duration the controls cannot show suggests none', () {
    expect(read('slow', 100, 0)!.split, isNull);
    expect(read('slow', 40, 60)!.split, isNull);
    expect(read('slow', 50, 45)!.split, isNull);
    expect(read('slow', 0, 60)!.split, isNull);
  });

  test('no judgement or an unknown speed reads as none', () {
    expect(PhotoAbsorption.fromJson(null), isNull);
    expect(read('instant', 100, 0), isNull);
  });

  test('the estimate carries it and keeps it when a food is corrected', () {
    final estimate = PhotoEstimate.fromJson({
      'name': 'Reis',
      'grams': 300,
      'carbs': 102,
      'items': [
        {'name': 'Reis', 'grams': 300, 'carbs': 102},
      ],
      'absorption': {'speed': 'fast', 'now_percent': 100, 'over_minutes': 0},
    });
    final item = estimate.items.single;

    expect(estimate.absorption!.speed, PhotoAbsorptionSpeed.fast);
    expect(
      estimate.replaced(item, item).absorption!.speed,
      PhotoAbsorptionSpeed.fast,
    );
  });

  test('a large plate judged fast is not split by its amount', () {
    expect(suggestion.choiceFor(carbs: 102, fat: 40), isNotNull);
    expect(
      suggestion.choiceFor(carbs: 102, fat: 40, advice: read('fast', 100, 0)),
      isNull,
    );
  });

  test('a small plate judged slow takes the split the model named', () {
    final split = suggestion.choiceFor(
      carbs: 40,
      fat: 10,
      advice: read('slow', 50, 120),
    )!;

    expect((split.nowPercent, split.overMinutes), (50, 120));
  });

  test('without a judgement the amount limits decide as before', () {
    expect(suggestion.choiceFor(carbs: 89, fat: 29), isNull);
    expect(suggestion.choiceFor(carbs: 20, fat: 30), suggestion.split);
  });

  test('suggestions switched off suggest nothing, judged or not', () {
    const off = SplitSuggestion(
      suggests: false,
      switchesOn: true,
      carbsLimit: 90,
      fatLimit: 30,
      split: SplitBolusChoice(enabled: true),
    );

    expect(off.choiceFor(carbs: 200, fat: 100), isNull);
    expect(
      off.choiceFor(carbs: 40, fat: 10, advice: read('slow', 50, 120)),
      isNull,
    );
  });
}

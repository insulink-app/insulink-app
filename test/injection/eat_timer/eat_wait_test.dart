import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/eat_timer/eat_wait.dart';
import 'package:insulink/src/pump/loop/loop_glucose.dart';

import '../../pump/loop_input.dart';

/// Every doubt has to end in no wait.
void main() {
  final now = DateTime(2026, 12, 17, 12);
  const policy = EatWait(lowMgdl: 75, longest: Duration(minutes: 15));

  int minutes(
    int mgdl, {
    double trend = 0,
    double carbs = 50,
    double fat = 5,
  }) => policy
      .forMeal(
        glucoseAt(now, mgdl: mgdl, trendPerMinute: trend),
        carbs: carbs,
        fat: fat,
      )
      .inMinutes;

  test('grows with the glucose up to the longest wait', () {
    expect(minutes(105), 0);
    expect(minutes(120), 7);
    expect(minutes(140), 15);
    expect(minutes(250, trend: 2), 15);
  });

  test('names why a meal gets no wait', () {
    String? reason(
      int mgdl, {
      double trend = 0,
      double carbs = 50,
      double fat = 5,
    }) => policy.skipReason(
      glucoseAt(now, mgdl: mgdl, trendPerMinute: trend),
      carbs: carbs,
      fat: fat,
    );

    expect(reason(140), isNull);
    expect(reason(99), 'below_floor');
    expect(reason(200, trend: -1.2), 'falling');
    expect(reason(140, carbs: 90), 'slow_meal');
    expect(reason(140, fat: 30), 'slow_meal');
    expect(reason(105), 'too_short');
    expect(
      policy.skipReason(
        LoopGlucose.from(SplayTreeMap(), now: now),
        carbs: 50,
        fat: 5,
      ),
      'no_reading',
    );
  });

  test('never waits near a low or into a quick fall', () {
    expect(minutes(99), 0);
    expect(minutes(200, trend: -1.2), 0);
  });

  test('a slow fall ends the wait before the floor is reached', () {
    const long = EatWait(lowMgdl: 75, longest: Duration(minutes: 30));
    final wait = long.forMeal(
      glucoseAt(now, mgdl: 116, trendPerMinute: -0.8),
      carbs: 50,
      fat: 5,
    );

    expect(wait.inMinutes, lessThanOrEqualTo(20));
    expect(116 - 0.8 * wait.inMinutes, greaterThanOrEqualTo(policy.floorMgdl));
  });

  test('a large or a fatty meal starts at once', () {
    expect(minutes(160, carbs: 90), 0);
    expect(minutes(160, fat: 30), 0);
  });

  test('no usable reading means no wait', () {
    final stale = LoopGlucose.from(
      archiveEndingAt(now, mgdl: 160),
      now: now.add(const Duration(minutes: 20)),
    );

    expect(policy.mustEatNow(stale), isTrue);
    expect(policy.forMeal(stale, carbs: 50, fat: 5), Duration.zero);
  });
}

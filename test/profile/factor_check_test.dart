import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/profile/bolus/factor_schedule.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/tuning/day_period.dart';
import 'package:insulink/src/profile/tuning/factor_check.dart';
import 'package:insulink/src/profile/tuning/tuning_sources.dart';

/// The bolus suggestion per stretch of the day: a breakfast that needs a
/// stronger carb ratio than dinner is told apart instead of averaged away.
void main() {
  final start = DateTime(2026, 5, 4);
  const days = 30;

  SplayTreeMap<int, int> flatArchive() {
    final archive = SplayTreeMap<int, int>();
    for (var step = 0; step < days * 24 * 12; step++) {
      final at = start.add(Duration(minutes: 2 + step * 5));
      archive[at.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute] =
          120;
    }
    return archive;
  }

  Meal meal(int day, int hour, double bolus) => Meal(
    time: start.add(Duration(days: day, hours: hour)),
    carbs: 60,
    glucoseMgdl: 120,
    bolus: bolus,
    entries: const [],
  );

  /// Breakfast took 6 U for 60 g and dinner 4 U, and glucose stayed level after
  /// both: 10 g per unit in the morning, 15 in the evening.
  List<FactorProposal> run() => FactorCheck(
    sources: TuningSources(
      archive: flatArchive(),
      meals: [
        for (var day = 0; day < days - 1; day++) ...[
          meal(day, 8, 6),
          meal(day, 19, 4),
        ],
      ],
      automationExcessAt: (_) => 0,
      now: start.add(const Duration(days: days)),
    ),
    bolus: ProfileBolusState(
      correctionSchedule: FactorSchedule.flat(35),
      carbSchedule: FactorSchedule.flat(15),
      maxBolus: 10,
      insulinDurationH: 3,
    ),
  ).proposals();

  test('each stretch of the day gets its own carb ratio', () {
    final carb = {
      for (final proposal in run())
        if (proposal.setting == 'carb') proposal.period: proposal.suggestion,
    };

    expect(carb.keys, unorderedEquals([DayPeriod.morning, DayPeriod.evening]));
    expect(carb[DayPeriod.morning]!.suggested, 10);
    expect(carb[DayPeriod.morning]!.isChange, isTrue);
    expect(carb[DayPeriod.evening]!.suggested, 15);
    expect(carb[DayPeriod.evening]!.isChange, isFalse);
  });

  test('a stretch is measured against the schedule over its own hours', () {
    final morning = run().firstWhere(
      (proposal) =>
          proposal.setting == 'carb' && proposal.period == DayPeriod.morning,
    );
    expect(morning.suggestion.current, 15);
  });
}

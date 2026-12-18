import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/injection/pre_bolus/pre_bolus_planner.dart';
import 'package:insulink/src/profile/bolus/factor_schedule.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';

import '../../pump/loop_input.dart';

/// When the offer goes up and how big it is. The limits are the point: no
/// offer near a low or into a falling glucose, and a dose the calculator's own
/// formula shrinks for a low reading.
void main() {
  const lectureHall = GeoPlace(50.1000, 7.1000);
  const canteen = GeoPlace(50.1010, 7.1010);
  const home = GeoPlace(50.2000, 7.2000);
  const lunch = MealRoutine(
    minuteOfDay: 11 * 60 + 45,
    carbs: 80,
    place: lectureHall,
  );

  PreBolusPlanner plannerWith({
    int leadMinutes = 20,
    int sharePercent = 50,
    int maxBolus = 10,
  }) => PreBolusPlanner(
    bolus: ProfileBolusState(
      correctionSchedule: FactorSchedule.flat(40),
      carbSchedule: FactorSchedule.flat(10),
      maxBolus: maxBolus,
      insulinDurationH: 4,
    ),
    targetMgdl: 110,
    lowMgdl: 75,
    lead: Duration(minutes: leadMinutes),
    sharePercent: sharePercent,
  );
  final planner = plannerWith();

  /// 2026-12-17 is a Thursday.
  DateTime thursdayAt(int hour, int minute) =>
      DateTime(2026, 12, 17, hour, minute);

  group('timing', () {
    test('opens twenty minutes ahead and stays open for ten', () {
      expect(planner.timely([lunch], thursdayAt(11, 24)), isEmpty);
      expect(planner.timely([lunch], thursdayAt(11, 25)), [lunch]);
      expect(planner.timely([lunch], thursdayAt(11, 34)), [lunch]);
      expect(planner.timely([lunch], thursdayAt(11, 35)), isEmpty);
    });

    test('follows the lead the user chose, never past the meal', () {
      final early = plannerWith(leadMinutes: 45);
      final short = plannerWith(leadMinutes: 5);

      expect(early.timely([lunch], thursdayAt(11, 0)), [lunch]);
      expect(early.timely([lunch], thursdayAt(11, 25)), isEmpty);
      expect(short.timely([lunch], thursdayAt(11, 44)), [lunch]);
      expect(short.timely([lunch], thursdayAt(11, 45)), isEmpty);
    });

    /// Getting up is known only some minutes after it happened, so the offer
    /// for a meal that follows it may come late, but never past the meal.
    test('a routine after getting up stays open until the meal', () {
      const breakfast = MealRoutine(
        minuteOfDay: 8 * 60,
        carbs: 40,
        place: home,
        afterWakeMinutes: 35,
        wakeSpan: (from: 6 * 60, to: 9 * 60),
      );
      final today = breakfast.on(thursdayAt(7, 25))!;

      expect(today.minuteOfDay, 8 * 60);
      expect(planner.timely([today], thursdayAt(7, 50)), [today]);
      expect(planner.timely([today], thursdayAt(8, 0)), isEmpty);
    });

    test('only where the routine happens', () {
      expect(planner.dueAt([lunch], canteen), lunch);
      expect(planner.dueAt([lunch], home), isNull);
      expect(planner.dueAt([lunch], null), isNull);
    });
  });

  group('glucose', () {
    final now = thursdayAt(11, 25);

    test('refused close to the low line', () {
      expect(planner.glucoseAllows(glucoseAt(now, mgdl: 99)), isFalse);
      expect(planner.glucoseAllows(glucoseAt(now, mgdl: 100)), isTrue);
    });

    test('refused while falling fast', () {
      final falling = glucoseAt(now, mgdl: 150, trendPerMinute: -2);

      expect(planner.glucoseAllows(falling), isFalse);
    });
  });

  group('dose', () {
    final now = thursdayAt(11, 25);

    test('half the usual meal at target', () {
      final offer = planner.offer(
        lunch,
        glucoseAt(now, mgdl: 110),
        iobUnits: 0,
        cobGrams: 0,
        now: now,
      );

      expect(offer!.units, 4.0);
    });

    test('follows the share the user chose, up to their maximum bolus', () {
      double? units(PreBolusPlanner chosen) => chosen
          .offer(
            lunch,
            glucoseAt(now, mgdl: 110),
            iobUnits: 0,
            cobGrams: 0,
            now: now,
          )
          ?.units;

      expect(units(plannerWith(sharePercent: 30)), closeTo(2.4, 0.001));
      expect(units(plannerWith(sharePercent: 100)), 8);
      expect(units(plannerWith(sharePercent: 100, maxBolus: 5)), 5);
    });

    test('a reading under target takes some off', () {
      final offer = planner.offer(
        lunch,
        glucoseAt(now, mgdl: 100),
        iobUnits: 0,
        cobGrams: 0,
        now: now,
      );

      expect(offer!.units, 3.75);
    });

    test('nothing worth offering gives no offer', () {
      const snack = MealRoutine(
        minuteOfDay: 11 * 60 + 45,
        carbs: 4,
        place: lectureHall,
      );

      final offer = planner.offer(
        snack,
        glucoseAt(now, mgdl: 110),
        iobUnits: 0,
        cobGrams: 0,
        now: now,
      );

      expect(offer, isNull);
    });
  });
}

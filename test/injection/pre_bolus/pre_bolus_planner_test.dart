import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/meal_place.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/injection/pre_bolus/pre_bolus_planner.dart';
import 'package:insulink/src/profile/bolus/factor_schedule.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';

import '../../pump/loop_input.dart';

/// When the offer goes up and how big it is. The limits are the point: no
/// offer near a low or into a falling glucose, and a dose the calculator's own
/// formula shrinks for a low reading.
void main() {
  const lectureHall = MealPlace(50.7272, 7.0851);
  const canteen = MealPlace(50.7265, 7.0880);
  const home = MealPlace(50.7532, 7.1132);
  const lunch = MealRoutine(
    weekend: false,
    minuteOfDay: 11 * 60 + 45,
    carbs: 80,
    place: lectureHall,
    days: 5,
  );

  final planner = PreBolusPlanner(
    bolus: ProfileBolusState(
      correctionSchedule: FactorSchedule.flat(40),
      carbSchedule: FactorSchedule.flat(10),
      maxBolus: 10,
      insulinDurationH: 4,
    ),
    targetMgdl: 110,
    lowMgdl: 75,
  );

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

    test('a weekday routine is not offered on a Saturday', () {
      expect(planner.timely([lunch], DateTime(2026, 12, 19, 11, 30)), isEmpty);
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
        weekend: false,
        minuteOfDay: 11 * 60 + 45,
        carbs: 4,
        place: lectureHall,
        days: 5,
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

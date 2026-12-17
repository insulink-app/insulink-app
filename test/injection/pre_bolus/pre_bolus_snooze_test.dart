import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/service/advisory_action.dart';
import 'package:insulink/src/injection/pre_bolus/meal_place.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/injection/pre_bolus/pre_bolus_snooze.dart';

/// Putting an offer off must bring the meal back, not the dose.
void main() {
  const offered = PreBolusSnooze(
    routine: MealRoutine(
      minuteOfDay: 12 * 60,
      carbs: 60,
      place: MealPlace(50.1, 7.1),
    ),
  );
  final due = DateTime(2026, 12, 17, 12);

  DateTime after(int minutes) => due.add(Duration(minutes: minutes));

  test('an offer that was not put off never comes back', () {
    expect(offered.isDue(due), isFalse);
    expect(offered.isOver(due), isFalse);
  });

  test('comes back at its time and lapses soon after', () {
    final snooze = offered.until(due);

    expect(snooze.isDue(after(-1)), isFalse);
    expect(snooze.isDue(after(0)), isTrue);
    expect(snooze.isDue(after(15)), isTrue);
    expect(snooze.isDue(after(16)), isFalse);
    expect(snooze.isOver(after(16)), isTrue);
  });

  test('round trips through storage', () {
    final parsed = PreBolusSnooze.parse(offered.until(due).encode())!;

    expect(parsed.dueAt, due);
    expect(parsed.routine.minuteOfDay, 12 * 60);
    expect(parsed.routine.carbs, 60);
    expect(parsed.routine.place.isNear(offered.routine.place), isTrue);
    expect(PreBolusSnooze.parse(offered.encode())!.dueAt, isNull);
    expect(PreBolusSnooze.parse('not json'), isNull);
  });

  test('the tap is read as putting off, never as a dose', () {
    final request = AdvisoryRequest.parse(
      '$preBolusSnoozeAction:2.0:120:${due.millisecondsSinceEpoch}',
    )!;

    expect(request.isSnooze, isTrue);
    expect(request.isBolus, isFalse);
    expect(request.isPreBolus, isFalse);
    expect(request.at, due);
  });
}

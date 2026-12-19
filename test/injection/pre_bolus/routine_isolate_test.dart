import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/eating_log.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview.dart';
import 'package:insulink/src/injection/pre_bolus/switched_off_routines.dart';
import 'package:insulink/src/injection/pre_bolus/wake_ups.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/named_place.dart';
import 'package:insulink/src/place/place_history.dart';

/// The routine search is handed to an isolate (`docs/PERFORMANCE.md`), so what
/// it takes and what it returns has to survive the way there and back.
void main() {
  const home = GeoPlace(50.2, 7.2);
  const office = GeoPlace(50.22, 7.23);
  final friday = DateTime(2026, 12, 18, 9);
  final workdays = [10, 11, 14, 15, 16, 17];

  PlaceStay stay(GeoPlace place, DateTime from, DateTime to) =>
      PlaceStay(place, from.millisecondsSinceEpoch, to.millisecondsSinceEpoch);

  test('an isolate finds the routines the caller would find itself', () async {
    const named = NamedPlaces([
      NamedPlace(id: 'work', name: 'Work', center: office, radiusMeters: 200),
    ]);
    final places = PlaceHistory([
      for (final day in workdays) ...[
        stay(home, DateTime(2026, 12, day), DateTime(2026, 12, day, 8)),
        stay(office, DateTime(2026, 12, day, 9), DateTime(2026, 12, day, 20)),
      ],
    ]).namedBy(named);
    final eating = EatingLog.of([
      for (final day in workdays.take(5))
        Meal(
          time: DateTime(2026, 12, day, 12),
          carbs: 60,
          glucoseMgdl: 120,
          bolus: 3,
          entries: const [],
        ),
    ]);
    final wakeUps = WakeUps({
      for (final day in workdays)
        DateTime(2026, 12, day): DateTime(2026, 12, day, 7),
    });
    RoutineOverview find() => RoutineOverview.from(
      places: places,
      named: named,
      eating: eating,
      wakeUps: wakeUps,
      lead: const Duration(minutes: 20),
      window: const Duration(days: 182),
      now: friday,
      switchedOff: const SwitchedOffRoutines.none(),
    );

    final here = find().routines.single;
    final there = (await Isolate.run(find)).routines.single;

    expect(there.minuteOfDay, here.minuteOfDay);
    expect(there.place.namedId, 'work');
    expect(
      (there.eatenDays, there.askedDays),
      (here.eatenDays, here.askedDays),
    );
    expect(there.weekdays, here.weekdays);
  });
}

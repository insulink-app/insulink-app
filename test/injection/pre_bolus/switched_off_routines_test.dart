import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/injection/pre_bolus/switched_off_routines.dart';
import 'package:insulink/src/place/geo_place.dart';

import '../../support/secure_storage_mock.dart';

/// A switched-off routine stays off when it is learned again. Every place and
/// time here is invented.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const home = GeoPlace(50.2000, 7.2000);
  const office = GeoPlace(50.1000, 7.1000);

  MealRoutine lunch({
    int minute = 12 * 60,
    GeoPlace place = office,
    int? afterWake,
  }) => MealRoutine(
    minuteOfDay: minute,
    carbs: 60,
    place: place,
    afterWakeMinutes: afterWake,
    wakeSpan: afterWake == null ? null : (from: 7 * 60, to: 8 * 60),
  );

  final off = const SwitchedOffRoutines.none().switched(lunch(), off: true);

  test('the same meal learned again stays off', () {
    expect(off.isOff(lunch(minute: 12 * 60 + 25)), isTrue);
    expect(off.isOff(lunch(minute: 12 * 60 + 40)), isFalse);
    expect(off.isOff(lunch(place: home)), isFalse);
    expect(off.isOff(lunch(afterWake: 12 * 60)), isFalse);
  });

  test('a place named since is still the same place', () {
    const named = GeoPlace(50.1005, 7.1005, namedId: 'office');

    expect(off.isOff(lunch(place: named)), isTrue);
  });

  test('switched on again, and kept in storage', () async {
    installSecureStorageMock();
    await off.save();

    final loaded = await SwitchedOffRoutines.load();

    expect(loaded.isOff(lunch()), isTrue);
    expect(loaded.switched(lunch(), off: false).isOff(lunch()), isFalse);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/meal_place.dart';
import 'package:insulink/src/injection/pre_bolus/place_history.dart';
import 'package:insulink/src/sport/training/cardio_models.dart';

import '../../support/secure_storage_mock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const home = MealPlace(50.2, 7.2);
  final start = DateTime(2026, 12, 17, 12);

  DateTime after(int minutes) => start.add(Duration(minutes: minutes));

  TrackPoint fix(int minutes, {double lat = 50.2}) => TrackPoint(
    lat: lat,
    lng: 7.2,
    tMs: after(minutes).millisecondsSinceEpoch,
  );

  PlaceHistory historyOf(List<TrackPoint> log) =>
      const PlaceHistory([]).extendedWith(log, now: after(60));

  test('jitter stays one stay, another place opens the next', () {
    final history = historyOf([
      fix(0),
      fix(1, lat: 50.2005),
      fix(2),
      fix(20, lat: 50.3),
    ]);

    expect(history.stays, hasLength(2));
    expect(history.placeAt(after(1))!.isNear(home), isTrue);
    expect(history.placeAt(after(20))!.isNear(home), isFalse);
  });

  test('nothing is claimed for a time without fixes', () {
    final history = historyOf([fix(0), fix(60)]);

    expect(history.stays, hasLength(2));
    expect(history.placeAt(after(15)), isNotNull);
    expect(history.placeAt(after(30)), isNull);
  });

  test('a fix already folded in is not added again', () {
    final once = historyOf([fix(0), fix(1)]);
    final twice = once.extendedWith([fix(0), fix(1), fix(2)], now: after(2));

    expect(twice.stays.single.toMs, after(2).millisecondsSinceEpoch);
  });

  test('old stays are dropped', () {
    final later = after(0).add(PlaceHistory.kept + const Duration(hours: 1));

    expect(
      historyOf([fix(0)]).extendedWith(const [], now: later).stays,
      isEmpty,
    );
  });

  test('survives storage, and garbage reads as empty', () async {
    final backing = installSecureStorageMock();
    const store = PlaceHistoryStore();

    await store.save(historyOf([fix(0), fix(1)]));

    expect((await store.load()).placeAt(after(1))!.isNear(home), isTrue);

    backing['injection.place_history'] = 'not json';

    expect((await store.load()).stays, isEmpty);
  });
}

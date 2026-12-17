import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/eating_log.dart';
import 'package:insulink/src/injection/pre_bolus/pre_bolus_settings.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';

import '../../support/secure_storage_mock.dart';

/// The meal log forgets after a fixed number of entries. What it forgot must
/// stay known here, and a gap must never read as days without eating.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Meal meal(int day, {double carbs = 60}) => Meal(
    time: DateTime(2026, 11, day, 12),
    carbs: carbs,
    glucoseMgdl: 120,
    bolus: 3,
    entries: const [],
  );

  List<int> days(EatingLog log) => [for (final one in log.starts) one.time.day];

  test('keeps what fell out of the meal log', () {
    final log = EatingLog.of([
      meal(1),
      meal(2),
      meal(3),
    ]).extendedWith([meal(3), meal(4)]);

    expect(days(log), [1, 2, 3, 4]);
    expect(log.since, meal(1).time);
  });

  test('an edited or deleted meal is taken over', () {
    final log = EatingLog.of([
      meal(1),
      meal(2),
      meal(3),
    ]).extendedWith([meal(1), meal(3, carbs: 5)]);

    expect(days(log), [1]);
  });

  test('starts over after a gap', () {
    final log = EatingLog.of([meal(1), meal(2)]).extendedWith([meal(9)]);

    expect(days(log), [9]);
    expect(log.since, meal(9).time);
  });

  test('an empty meal log changes nothing', () {
    expect(days(EatingLog.of([meal(1)]).extendedWith(const [])), [1]);
  });

  test('forgets what no window can reach', () {
    final now = meal(
      1,
    ).time.add(PreBolusSettings.longestWindow + const Duration(days: 1));
    final log = EatingLog.of([meal(1), meal(5)]).prunedAt(now);

    expect(days(log), [5]);
    expect(log.since!.isAfter(meal(1).time), isTrue);
  });

  test('survives storage, and garbage reads as empty', () async {
    final backing = installSecureStorageMock();
    const store = EatingLogStore();

    await store.save(EatingLog.of([meal(1), meal(2)]));
    final loaded = await store.load();

    expect(days(loaded), [1, 2]);
    expect(days(loaded.extendedWith([meal(2), meal(3)])), [1, 2, 3]);

    backing['injection.eating_log'] = 'not json';

    expect((await store.load()).since, isNull);
  });
}

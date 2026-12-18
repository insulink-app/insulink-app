import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/google_health/intraday_pulse_store.dart';

void main() {
  const store = IntradayPulseStore();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('keeps the last 90 calendar days and leaves older ones out', () async {
    final now = DateTime.now();
    final kept = DateTime(now.year, now.month, now.day - 89, 12);
    final older = DateTime(now.year, now.month, now.day - 90, 12);
    final touched = await store.merge([
      (at: kept, bpm: 60),
      (at: older, bpm: 61),
    ]);
    expect(touched, hasLength(1));
    expect(await store.days(), hasLength(1));
    expect(await store.rangeCurve(older, now), [(at: kept, bpm: 60)]);
  });

  test('a day falls out once it is older than the window', () async {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day - 89, 12);
    await store.merge([(at: day, bpm: 60)]);
    FlutterSecureStorage.setMockInitialValues({
      'gh.pulse.index': '["2000-01-01"]',
      'gh.pulse.2000-01-01': '[[1,60]]',
    });
    await store.merge([(at: now, bpm: 70)]);
    expect(await store.days(), hasLength(1));
    expect(await store.samplesForDays(['2000-01-01']), isEmpty);
  });

  test(
    'bucketByMinute averages samples sharing a minute, keyed by minute-epoch',
    () {
      final minute = DateTime(2026, 7, 9, 16, 4);
      final next = DateTime(2026, 7, 9, 16, 5);
      final buckets = store.bucketByMinute([
        (at: minute.add(const Duration(seconds: 2)), bpm: 60),
        (at: minute.add(const Duration(seconds: 40)), bpm: 70),
        (at: next.add(const Duration(seconds: 10)), bpm: 90),
      ]);

      final minuteKey = minute.millisecondsSinceEpoch ~/ 60000;
      final nextKey = next.millisecondsSinceEpoch ~/ 60000;
      expect(buckets[minuteKey], 65);
      expect(buckets[nextKey], 90);
      expect(buckets.length, 2);
    },
  );
}

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/google_health/google_health_archive_merge.dart';
import 'package:insulink/src/google_health/google_health_models.dart';

void main() {
  const night = [
    SleepSegment(stage: SleepStage.deep, startMs: 1000, endMs: 5000),
  ];
  const sleptDay = GoogleHealthDay(
    dateKey: '2026-12-03',
    restingHr: 55,
    sleepMinutes: 420,
    sleepStages: SleepStages(deep: 420),
    sleepTimeline: night,
  );

  test('a fresh read without sleep keeps the archived night', () {
    const fresh = GoogleHealthDay(dateKey: '2026-12-03', restingHr: 57);
    final merged = const GoogleHealthArchiveMerge([
      sleptDay,
    ]).withFresh([fresh]);
    expect(merged.single.restingHr, 57);
    expect(merged.single.sleepMinutes, 420);
    expect(merged.single.sleepTimeline, night);
    expect(merged.single.sleepStages?.deep, 420);
  });

  test('a fresh value replaces the archived one', () {
    const fresh = GoogleHealthDay(dateKey: '2026-12-03', sleepMinutes: 450);
    final merged = const GoogleHealthArchiveMerge([
      sleptDay,
    ]).withFresh([fresh]);
    expect(merged.single.sleepMinutes, 450);
  });

  test('the account copy only fills gaps, the local night wins', () {
    const account = GoogleHealthDay(
      dateKey: '2026-12-03',
      sleepMinutes: 100,
      respiratoryRate: 14,
    );
    final merged = const GoogleHealthArchiveMerge([
      sleptDay,
    ]).withAccount([account]);
    expect(merged.single.sleepMinutes, 420);
    expect(merged.single.respiratoryRate, 14);
  });

  test('new days from either side are added in date order', () {
    const later = GoogleHealthDay(dateKey: '2026-12-04', sleepMinutes: 400);
    const earlier = GoogleHealthDay(dateKey: '2026-12-01', sleepMinutes: 380);
    final merged = const GoogleHealthArchiveMerge([
      sleptDay,
    ]).withAccount([later, earlier]);
    expect(merged.map((day) => day.dateKey), [
      '2026-12-01',
      '2026-12-03',
      '2026-12-04',
    ]);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/google_health/heart_rate_period.dart';
import 'package:insulink/src/google_health/pulse_day_summary.dart';

/// The week and month views sum the minute samples up per local day and step
/// through calendar weeks and months.
void main() {
  group('PulseDaySummaries', () {
    final summaries = PulseDaySummaries.of([
      (at: DateTime(2026, 12, 21, 0, 0), bpm: 50),
      (at: DateTime(2026, 12, 21, 12, 0), bpm: 70),
      (at: DateTime(2026, 12, 21, 23, 59), bpm: 120),
      (at: DateTime(2026, 12, 23, 8, 0), bpm: 64),
    ]);

    test('one summary per local day with samples, ascending', () {
      expect(summaries.days.map((day) => day.day), [
        DateTime(2026, 12, 21),
        DateTime(2026, 12, 23),
      ]);
      final monday = summaries.on(DateTime(2026, 12, 21, 15))!;
      expect((monday.min, monday.max, monday.average), (50, 120, 80.0));
    });

    test('a day without samples is absent', () {
      expect(summaries.on(DateTime(2026, 12, 22)), isNull);
    });

    test('the stretch weighs every sample alike', () {
      expect((summaries.min, summaries.max), (50, 120));
      expect(summaries.average, (50 + 70 + 120 + 64) / 4);
    });

    test('no samples, no days', () {
      expect(PulseDaySummaries.of(const []).isEmpty, isTrue);
    });
  });

  group('HeartRatePeriod', () {
    test('a week runs Monday to Sunday', () {
      final week = HeartRatePeriod.week(DateTime(2026, 12, 26, 18));
      expect(week.start, DateTime(2026, 12, 21));
      expect(week.lastDay, DateTime(2026, 12, 27));
      expect(week.dayCount, 7);
      expect(week.contains(DateTime(2026, 12, 27, 23, 59)), isTrue);
      expect(week.contains(DateTime(2026, 12, 28)), isFalse);
    });

    test('weeks step across the year and a daylight saving change', () {
      final week = HeartRatePeriod.week(DateTime(2026, 12, 30));
      expect(week.next.start, DateTime(2027, 1, 4));
      final spring = HeartRatePeriod.week(DateTime(2026, 3, 29));
      expect(spring.dayCount, 7);
      expect(spring.next.start, DateTime(2026, 3, 30));
      expect(spring.next.previous, spring);
    });

    test('a month has its own number of days', () {
      final february = HeartRatePeriod.month(DateTime(2026, 2, 14));
      expect(february.start, DateTime(2026, 2));
      expect(february.dayCount, 28);
      expect(february.lastDay, DateTime(2026, 2, 28));
      expect(february.previous.start, DateTime(2026, 1));
      expect(february.next.start, DateTime(2026, 3));
      expect(HeartRatePeriod.month(DateTime(2026, 12, 5)).dayCount, 31);
    });

    test('the interval names the period', () {
      final moment = DateTime(2026, 12, 26);
      expect(
        HeartRatePeriod.of(HeartRateInterval.month, moment),
        HeartRatePeriod.month(moment),
      );
      expect(
        HeartRatePeriod.of(HeartRateInterval.week, moment),
        HeartRatePeriod.week(moment),
      );
    });
  });
}

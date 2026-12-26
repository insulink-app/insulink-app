import 'package:insulink/src/google_health/intraday_pulse_store.dart';

/// The pulse of one local calendar day: its lowest and highest bpm, and the
/// sum and number of its samples, from which the mean follows.
class PulseDaySummary {
  const PulseDaySummary({
    required this.day,
    required this.min,
    required this.max,
    required this.total,
    required this.count,
  });

  /// Local midnight of the day.
  final DateTime day;
  final int min;
  final int max;
  final int total;
  final int count;

  double get average => total / count;

  /// The day with one more sample of [bpm].
  PulseDaySummary including(int bpm) => PulseDaySummary(
    day: day,
    min: bpm < min ? bpm : min,
    max: bpm > max ? bpm : max,
    total: total + bpm,
    count: count + 1,
  );
}

/// A stretch of days summed up per day, for the week and month views of the
/// heart-rate page: one [PulseDaySummary] per day that has samples, ascending.
/// A day without samples is absent, so the chart leaves a gap there.
class PulseDaySummaries {
  const PulseDaySummaries(this.days);

  /// The [samples] grouped by their local calendar day.
  factory PulseDaySummaries.of(Iterable<PulseSample> samples) {
    final byDay = <DateTime, PulseDaySummary>{};
    for (final sample in samples) {
      final local = sample.at.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      final known = byDay[day];
      byDay[day] = known == null
          ? PulseDaySummary(
              day: day,
              min: sample.bpm,
              max: sample.bpm,
              total: sample.bpm,
              count: 1,
            )
          : known.including(sample.bpm);
    }
    final ascending = byDay.keys.toList()..sort();
    return PulseDaySummaries([for (final day in ascending) byDay[day]!]);
  }

  final List<PulseDaySummary> days;

  bool get isEmpty => days.isEmpty;

  /// The summary of the calendar day [day] falls on, null for a day without
  /// samples.
  PulseDaySummary? on(DateTime day) {
    for (final summary in days) {
      if (summary.day.year == day.year &&
          summary.day.month == day.month &&
          summary.day.day == day.day) {
        return summary;
      }
    }
    return null;
  }

  /// The lowest bpm of the stretch. Only for a stretch that is not empty.
  int get min =>
      days.map((day) => day.min).reduce((low, bpm) => bpm < low ? bpm : low);

  /// The highest bpm of the stretch. Only for a stretch that is not empty.
  int get max =>
      days.map((day) => day.max).reduce((high, bpm) => bpm > high ? bpm : high);

  /// The mean over every sample of the stretch, so a day with few samples
  /// weighs less than a full one. Only for a stretch that is not empty.
  double get average {
    final total = days.fold(0, (sum, day) => sum + day.total);
    final count = days.fold(0, (sum, day) => sum + day.count);
    return total / count;
  }
}

import 'package:insulink/src/google_health/heart_rate_period.dart';
import 'package:insulink/src/google_health/intraday_pulse_store.dart';
import 'package:insulink/src/google_health/pulse_day_summary.dart';
import 'package:insulink/src/google_health/pulse_sync.dart';

/// Where the week and month views get their days from: the minute samples the
/// phone keeps, and the account for a period older than that. Health Connect
/// is left out on purpose, a month of its raw samples is far too many to read
/// for thirty bars (docs/HEART_RATE_PAGE.md).
class HeartRatePeriodSource {
  const HeartRatePeriodSource();

  static const _store = IntradayPulseStore();

  /// The periods read in this process, so paging back shows them at once.
  static final Map<HeartRatePeriod, PulseDaySummaries> _memory = {};

  /// What the last read of [period] found, null before the first one.
  PulseDaySummaries? remembered(HeartRatePeriod period) => _memory[period];

  /// The days of [period], read afresh and remembered.
  Future<PulseDaySummaries> summaries(HeartRatePeriod period) async {
    final lastMoment = period.end.subtract(const Duration(milliseconds: 1));
    var samples = await _store.rangeCurve(period.start, lastMoment);
    if (samples.isEmpty && period.start.isBefore(_store.keepsFrom)) {
      samples = await PulseSync().fetchBetween(period.start, lastMoment);
    }
    return _memory[period] = PulseDaySummaries.of(samples);
  }
}

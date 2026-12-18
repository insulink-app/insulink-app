import '../../google_health/intraday_pulse_store.dart';
import '../../google_health/sleep/wake_up.dart';
import 'wake_ups.dart';

/// Reads the wake-ups off the stored minute pulse (`IntradayPulseStore`), the
/// past ones for learning and today's for the offer.
///
/// The band's pulse reaches the store every few minutes, so today's wake-up is
/// known some minutes after it happened. It is read again on every call until
/// the morning is over: a user back in bed within the detector's gap moves the
/// end of the night on, and only then is it kept for the day.
class WakeUpSource {
  WakeUpSource([this._pulse = const IntradayPulseStore()]);

  final IntradayPulseStore _pulse;
  ({DateTime day, DateTime? wake})? _today;

  /// From this hour on, what was read stays for the day.
  static const int _morningOverHour = 11;

  /// The wake-ups of the [window] before the day of [now], as far as the
  /// pulse store reaches back.
  Future<WakeUps> history({
    required Duration window,
    required DateTime now,
  }) async {
    final from = DateTime(now.year, now.month, now.day - window.inDays);
    final until = DateTime(now.year, now.month, now.day);
    final evening = DateTime(from.year, from.month, from.day - 1, 20);
    return WakeUps.fromPulse(
      await _byMinute(evening, until),
      from: from,
      until: until,
    );
  }

  /// When the user got up today, once the pulse shows it.
  Future<DateTime?> today(DateTime now) async {
    final day = DateTime(now.year, now.month, now.day);
    final known = _today;
    if (known != null && known.day == day) {
      return known.wake;
    }
    final evening = DateTime(now.year, now.month, now.day - 1, 20);
    final pulse = await _byMinute(evening, now);
    final wake = const WakeUpDetector().on(day, pulse, now: now);
    if (now.hour >= _morningOverHour) {
      _today = (day: day, wake: wake);
    }
    return wake;
  }

  Future<Map<int, int>> _byMinute(DateTime from, DateTime to) async => {
    for (final sample in await _pulse.rangeCurve(from, to))
      sample.at.millisecondsSinceEpoch ~/ 60000: sample.bpm,
  };
}

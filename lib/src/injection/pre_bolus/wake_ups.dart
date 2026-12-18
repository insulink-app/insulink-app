import '../../google_health/sleep/wake_up.dart';

/// When the user got up, per day: what a routine that follows the morning is
/// counted from (`docs/PRE_BOLUS.md`).
class WakeUps {
  const WakeUps(this._byDay);

  const WakeUps.none() : _byDay = const {};

  /// The wake-ups of the days from [from] up to [until], exclusive, read off
  /// the bpm per epoch minute in [pulse].
  factory WakeUps.fromPulse(
    Map<int, int> pulse, {
    required DateTime from,
    required DateTime until,
  }) {
    const detector = WakeUpDetector();
    final byDay = <DateTime, DateTime>{};
    for (
      var day = DateTime(from.year, from.month, from.day);
      day.isBefore(until);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      if (detector.on(day, pulse) case final wake?) {
        byDay[day] = wake;
      }
    }
    return WakeUps(byDay);
  }

  /// Keyed by local midnight.
  final Map<DateTime, DateTime> _byDay;

  /// When the user got up on the day of [moment], if the pulse tells.
  DateTime? on(DateTime moment) =>
      _byDay[DateTime(moment.year, moment.month, moment.day)];
}

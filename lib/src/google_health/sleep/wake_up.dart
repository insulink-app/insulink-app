import 'package:insulink/src/analysis/compression/night_sleep.dart';

/// When the user got up, read off the minute pulse (`docs/PRE_BOLUS.md`).
///
/// It is the end of the night's sleep as [NightSleepDetector] finds it, the
/// same reading the compression filter uses. Health Connect's own sleep
/// sessions would be finer, but the band syncs them hours late, so they cannot
/// tell the morning while it happens. Learning from the same reading that the
/// live offer waits for keeps the two in step.
///
/// A sleep that still runs at 10:30 has no wake-up: the detector looks only
/// until 11:00, and the user may well be asleep still. Read live, the end has
/// to lie [confirm] back, so the last minutes of a sleep that goes on are not
/// taken for a morning.
class WakeUpDetector {
  const WakeUpDetector();

  /// How long the pulse has to stay up before the user counts as up.
  static const Duration confirm = Duration(minutes: 10);

  /// When the user got up on [day], from the bpm per epoch minute in [pulse].
  /// With [now], only a wake-up at least [confirm] before it counts.
  DateTime? on(DateTime day, Map<int, int> pulse, {DateTime? now}) {
    final evening = DateTime(day.year, day.month, day.day - 1);
    final night = const NightSleepDetector().detect(evening, pulse);
    if (night == null || night.to.isAfter(_latestOn(day))) {
      return null;
    }
    if (now != null && now.difference(night.to) < confirm) {
      return null;
    }
    return night.to;
  }

  /// The latest wake-up that is read: past it the night may simply go on
  /// beyond the detector's window.
  DateTime _latestOn(DateTime day) =>
      DateTime(day.year, day.month, day.day, 10, 30);
}

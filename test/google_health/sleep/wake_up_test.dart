import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/google_health/sleep/wake_up.dart';

/// Getting up is the end of the night's sleep in the minute pulse. Every
/// value here is invented.
void main() {
  final day = DateTime(2026, 3, 10);

  /// A resting pulse of 52 from [asleep] to [awake], 78 around it, from
  /// 19:00 the evening before until [until].
  Map<int, int> pulse({
    required DateTime asleep,
    required DateTime awake,
    required DateTime until,
  }) {
    final byMinute = <int, int>{};
    for (
      var at = DateTime(2026, 3, 9, 19);
      at.isBefore(until);
      at = at.add(const Duration(minutes: 1))
    ) {
      final sleeping = !at.isBefore(asleep) && at.isBefore(awake);
      byMinute[at.millisecondsSinceEpoch ~/ 60000] = sleeping ? 52 : 78;
    }
    return byMinute;
  }

  final bedtime = DateTime(2026, 3, 9, 23, 20);
  final gotUp = DateTime(2026, 3, 10, 7, 40);

  test('the end of the night is when the user got up', () {
    final wake = const WakeUpDetector().on(
      day,
      pulse(asleep: bedtime, awake: gotUp, until: DateTime(2026, 3, 10, 12)),
    )!;

    expect(wake.difference(gotUp).inMinutes.abs(), lessThanOrEqualTo(2));
  });

  test('read live, the pulse has to stay up for a while', () {
    final soon = DateTime(2026, 3, 10, 7, 44);
    final later = DateTime(2026, 3, 10, 7, 58);
    const detector = WakeUpDetector();

    expect(
      detector.on(
        day,
        pulse(asleep: bedtime, awake: gotUp, until: soon),
        now: soon,
      ),
      isNull,
    );
    expect(
      detector.on(
        day,
        pulse(asleep: bedtime, awake: gotUp, until: later),
        now: later,
      ),
      isNotNull,
    );
  });

  test('a user still asleep while it is read is not up', () {
    final now = DateTime(2026, 3, 10, 6, 30);

    final wake = const WakeUpDetector().on(
      day,
      pulse(asleep: bedtime, awake: gotUp, until: now),
      now: now,
    );

    expect(wake, isNull);
  });

  test('a sleep that runs past the morning has no wake-up', () {
    final wake = const WakeUpDetector().on(
      day,
      pulse(
        asleep: bedtime,
        awake: DateTime(2026, 3, 10, 11, 30),
        until: DateTime(2026, 3, 10, 12),
      ),
    );

    expect(wake, isNull);
  });
}

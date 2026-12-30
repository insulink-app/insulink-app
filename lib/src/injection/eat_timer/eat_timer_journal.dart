import '../../cgm/account_event_log.dart';
import '../../cgm/event_facts.dart';
import '../../pump/loop/loop_glucose.dart';
import 'eat_timer.dart';

/// Writes every step of a meal's wait before eating to the event log, and
/// with it to the account (`docs/EAT_TIMER.md`, What is recorded).
///
/// Nothing about a wait may have to be worked out from the glucose archive
/// afterwards: whether it helps can only be judged from what was decided, on
/// which numbers, and what the user did then. So a meal that gets no wait is
/// written down too, with the reason.
class EatTimerJournal {
  const EatTimerJournal([this._log = const AccountEventLog()]);

  final AccountEventLog _log;

  /// A wait began: how long it asks for and what it was sized from.
  Future<void> waiting(EatTimer timer, Map<String, String> sizedFrom) =>
      _log.record(
        'eat_wait',
        value: timer.plannedMinutes,
        detail: EventFacts(null, sizedFrom).encode(),
      );

  /// A meal got no wait, and [reason] says why.
  Future<void> skipped(String reason, Map<String, String> sizedFrom) =>
      _log.record(
        'eat_wait_skipped',
        detail: EventFacts(reason, sizedFrom).encode(),
      );

  /// The user was told to eat, after the minutes waited so far: on time, or
  /// [early] because [glucose] no longer allowed waiting.
  Future<void> eatNow(
    EatTimer timer,
    LoopGlucose glucose, {
    required bool early,
    required DateTime now,
  }) => _log.record(
    'eat_now',
    value: timer.minutesSinceStart(now),
    detail: EventFacts(early ? 'early' : 'on_time', {
      ...reading(glucose),
      ..._meal(timer),
    }).encode(),
  );

  /// The timer is gone after the minutes since it started. [how]: `eating`
  /// when the user said so, `unanswered` when they never did, `replaced` when
  /// the next meal took its place.
  Future<void> ended(EatTimer timer, String how, DateTime now) => _log.record(
    'eat_wait_ended',
    value: timer.minutesSinceStart(now),
    detail: EventFacts(how, _meal(timer)).encode(),
  );

  /// The reading a decision was made on, nothing for one that cannot be used.
  Map<String, String> reading(LoopGlucose glucose) => {
    if (glucose.isUsable) 'glucose': '${glucose.mgdl}',
    if (glucose.isUsable) 'trend': glucose.trendPerMinute.toStringAsFixed(1),
  };

  Map<String, String> _meal(EatTimer timer) => {
    if (timer.mealKey case final key?) 'meal': '$key',
  };
}

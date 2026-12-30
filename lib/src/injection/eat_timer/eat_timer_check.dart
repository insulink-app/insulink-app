import '../../cgm/service/alarms.dart';
import '../../profile/glucose/profile_glucose_state.dart';
import '../../pump/loop/loop_glucose.dart';
import 'eat_timer.dart';
import 'eat_timer_journal.dart';
import 'eat_wait.dart';

/// Posts the wait of a running [EatTimer] and ends it from the service's tick:
/// when its time is up, or at once when the glucose no longer allows waiting
/// (`docs/EAT_TIMER.md`).
///
/// Lives as long as the service, so the wait is posted once per timer. A
/// restarted service posts it again, which only refreshes the same
/// notification. What it does to a timer goes to the event log
/// ([EatTimerJournal]).
class EatTimerCheck {
  EatTimerCheck(
    this._alarms, {
    required this.readGlucose,
    this.journal = const EatTimerJournal(),
  });

  final G7AlarmManager _alarms;
  final Future<LoopGlucose> Function() readGlucose;
  final EatTimerJournal journal;

  static const _store = EatTimerStore();

  /// When the wait on the shade ends; null while none is posted.
  DateTime? _postedUntil;

  Future<void> tick(DateTime now) async {
    final timer = await _store.load();
    if (timer == null) {
      await _withdrawWait();
      return;
    }
    if (timer.isOver(now)) {
      await _store.clear();
      await journal.ended(timer, 'unanswered', now);
      return;
    }
    if (timer.announced) {
      return;
    }
    await _waitOrEat(timer, now);
  }

  /// Keeps the wait posted while the glucose allows it, else says eat now.
  Future<void> _waitOrEat(EatTimer timer, DateTime now) async {
    final glucose = await readGlucose();
    final early = timer.isWaiting(now);
    if (early && !await _mustEatNow(glucose)) {
      await _postWait(timer, now);
      return;
    }
    await _store.save(timer.announcedAt(now));
    _postedUntil = null;
    await _alarms.notifyEatNow(glucose, early: early);
    await journal.eatNow(timer, glucose, early: early, now: now);
  }

  Future<void> _postWait(EatTimer timer, DateTime now) async {
    if (_postedUntil == timer.eatAt) {
      return;
    }
    _postedUntil = timer.eatAt;
    await _alarms.notifyEatWait(timer, now);
  }

  /// The UI takes the wait off the shade when the user starts eating. This
  /// covers a wait posted by a tick that raced that.
  Future<void> _withdrawWait() async {
    if (_postedUntil == null) {
      return;
    }
    _postedUntil = null;
    await _alarms.clearEatTimer();
  }

  /// The longest wait plays no part in this question.
  Future<bool> _mustEatNow(LoopGlucose glucose) async => EatWait(
    lowMgdl: (await ProfileGlucoseState.loadThresholds()).low,
    longest: Duration.zero,
  ).mustEatNow(glucose);
}

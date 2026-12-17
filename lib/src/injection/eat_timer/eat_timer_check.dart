import '../../cgm/service/alarms.dart';
import '../../profile/glucose/profile_glucose_state.dart';
import '../../pump/loop/loop_glucose.dart';
import 'eat_timer.dart';
import 'eat_wait.dart';

/// Ends a running [EatTimer] from the service's tick: when its time is up, or
/// at once when the glucose no longer allows waiting (`docs/EAT_TIMER.md`).
class EatTimerCheck {
  const EatTimerCheck(this._alarms, {required this.readGlucose});

  final G7AlarmManager _alarms;
  final Future<LoopGlucose> Function() readGlucose;

  static const _store = EatTimerStore();

  Future<void> tick(DateTime now) async {
    final timer = await _store.load();
    if (timer == null) {
      return;
    }
    if (timer.isOver(now)) {
      await _store.clear();
      return;
    }
    if (timer.announced) {
      return;
    }
    final glucose = await readGlucose();
    final early = timer.isWaiting(now);
    if (early && !await _mustEatNow(glucose)) {
      return;
    }
    await _store.save(timer.announcedAt(now));
    await _alarms.notifyEatNow(glucose, early: early);
  }

  /// The longest wait plays no part in this question.
  Future<bool> _mustEatNow(LoopGlucose glucose) async => EatWait(
    lowMgdl: (await ProfileGlucoseState.loadThresholds()).low,
    longest: Duration.zero,
  ).mustEatNow(glucose);
}

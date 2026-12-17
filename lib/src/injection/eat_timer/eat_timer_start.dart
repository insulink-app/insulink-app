import '../../profile/glucose/profile_glucose_state.dart';
import '../../pump/loop/loop_glucose.dart';
import 'eat_timer.dart';
import 'eat_timer_settings.dart';
import 'eat_wait.dart';

/// Starts the [EatTimer] of one meal, once its dose is known to be in
/// (`docs/EAT_TIMER.md`).
///
/// Holds the meal's numbers rather than a context, because the calculator is
/// long closed when the pod confirms.
class EatTimerStart {
  const EatTimerStart({
    required this.carbs,
    required this.fat,
    required this.readGlucose,
  });

  final double carbs;
  final double fat;
  final LoopGlucose Function() readGlucose;

  /// A new meal replaces a timer still running. A dose without a meal leaves
  /// it alone.
  Future<void> begin() async {
    if (carbs < EatWait.minCarbs || !await EatTimerSettings.enabled.load()) {
      return;
    }
    final wait = EatWait(
      lowMgdl: (await ProfileGlucoseState.loadThresholds()).low,
      longest: Duration(minutes: await EatTimerSettings.longestWait.load()),
    ).forMeal(readGlucose(), carbs: carbs, fat: fat);
    await const EatTimerStore().save(
      EatTimer(
        eatAt: DateTime.now().add(wait),
        announced: wait == Duration.zero,
      ),
    );
  }
}

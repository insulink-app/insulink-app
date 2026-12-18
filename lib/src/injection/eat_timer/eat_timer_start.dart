import '../../profile/glucose/profile_glucose_state.dart';
import '../../pump/loop/loop_glucose.dart';
import 'eat_timer.dart';
import 'eat_timer_prompt.dart';
import 'eat_timer_settings.dart';
import 'eat_timer_shade.dart';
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
    required this.mealKey,
    required this.readGlucose,
    this.prompt = const EatTimerPrompt(null),
  });

  final double carbs;
  final double fat;

  /// The [Meal.logKey] the overview opens the meal by.
  final int mealKey;
  final LoopGlucose Function() readGlucose;
  final EatTimerPrompt prompt;

  /// A new meal replaces a timer still running. A dose without a meal leaves
  /// it alone. A wait is announced at once: the service posts its notification
  /// and, with the app in front, a dialog says it. No wait shows nothing at
  /// all: "eat now" right after the bolus is what the user does anyway.
  Future<void> begin() async {
    if (carbs < EatWait.minCarbs || !await EatTimerSettings.enabled.load()) {
      return;
    }
    final timer = await _timer();
    if (!timer.isWaiting(DateTime.now())) {
      await const EatTimerStore().clear();
      return;
    }
    await const EatTimerStore().save(timer);
    const EatTimerShade().nudge();
    prompt.show(timer);
  }

  Future<EatTimer> _timer() async {
    final wait = EatWait(
      lowMgdl: (await ProfileGlucoseState.loadThresholds()).low,
      longest: Duration(minutes: await EatTimerSettings.longestWait.load()),
    ).forMeal(readGlucose(), carbs: carbs, fat: fat);
    return EatTimer(
      eatAt: DateTime.now().add(wait),
      announced: wait == Duration.zero,
      mealKey: mealKey,
    );
  }
}

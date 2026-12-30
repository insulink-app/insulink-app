import '../../profile/glucose/profile_glucose_state.dart';
import '../../pump/loop/loop_glucose.dart';
import 'eat_timer.dart';
import 'eat_timer_journal.dart';
import 'eat_timer_prompt.dart';
import 'eat_timer_settings.dart';
import 'eat_timer_shade.dart';
import 'eat_wait.dart';

/// Starts the [EatTimer] of one meal, once its dose is known to be in
/// (`docs/EAT_TIMER.md`), and writes down what was decided either way
/// ([EatTimerJournal]).
///
/// Holds the meal's numbers rather than a context, because the calculator is
/// long closed when the pod confirms.
class EatTimerStart {
  const EatTimerStart({
    required this.carbs,
    required this.fat,
    required this.mealKey,
    required this.readGlucose,
    this.barredBy,
    this.prompt = const EatTimerPrompt(null),
    this.journal = const EatTimerJournal(),
  });

  final double carbs;
  final double fat;

  /// The [Meal.logKey] the overview opens the meal by.
  final int mealKey;
  final LoopGlucose Function() readGlucose;

  /// Why this meal cannot wait whatever its glucose says, as the event log
  /// names it: `no_dose`, `pre_bolus`, `split`. Null when the rule decides.
  final String? barredBy;
  final EatTimerPrompt prompt;
  final EatTimerJournal journal;

  /// A new meal replaces a timer still running. A dose without a meal leaves
  /// it alone, and so does a snack or a meal that is barred from waiting. A
  /// wait is announced at once: the service posts its notification and, with
  /// the app in front, a dialog says it. No wait shows nothing at all: "eat
  /// now" right after the bolus is what the user does anyway. It is still
  /// written to the event log, with the reason.
  Future<void> begin() async {
    if (carbs <= 0 || !await EatTimerSettings.enabled.load()) {
      return;
    }
    final rule = EatWait(
      lowMgdl: (await ProfileGlucoseState.loadThresholds()).low,
      longest: Duration(minutes: await EatTimerSettings.longestWait.load()),
    );
    final glucose = readGlucose();
    final sizedFrom = _sizedFrom(rule, glucose);
    final barred = barredBy ?? (carbs < EatWait.minCarbs ? 'small_meal' : null);
    if (barred != null) {
      return journal.skipped(barred, sizedFrom);
    }
    await _endRunning();
    final reason = rule.skipReason(glucose, carbs: carbs, fat: fat);
    if (reason != null) {
      return journal.skipped(reason, sizedFrom);
    }
    final wait = rule.forMeal(glucose, carbs: carbs, fat: fat);
    await _start(wait, sizedFrom);
  }

  Future<void> _start(Duration wait, Map<String, String> sizedFrom) async {
    final now = DateTime.now();
    final timer = EatTimer(
      eatAt: now.add(wait),
      mealKey: mealKey,
      startedAt: now,
    );
    await const EatTimerStore().save(timer);
    const EatTimerShade().nudge();
    prompt.show(timer);
    await journal.waiting(timer, sizedFrom);
  }

  /// Takes the timer of the meal before this one away, and says so in the log
  /// when the user had not yet answered it.
  Future<void> _endRunning() async {
    const store = EatTimerStore();
    final running = await store.load();
    await store.clear();
    if (running != null) {
      await journal.ended(running, 'replaced', DateTime.now());
    }
  }

  /// Everything the decision went by, for the event log.
  Map<String, String> _sizedFrom(EatWait rule, LoopGlucose glucose) => {
    ...journal.reading(glucose),
    'carbs': '${carbs.round()}',
    'fat': '${fat.round()}',
    'low': '${rule.lowMgdl}',
    'longest': '${rule.longest.inMinutes}',
    'meal': '$mealKey',
  };
}

import 'package:insulink/src/pump/loop/loop_micro_bolus_settings.dart';
import 'package:insulink/src/pump/pod_controller.dart';
import 'package:insulink/src/pump/pod_store.dart';

/// Lets a manual bolus wait for a micro bolus the automation is still giving.
///
/// The pod refuses a bolus while another one runs. A micro bolus takes about
/// two seconds per 0.05 U, so without this a meal bolus confirmed in that window
/// would be refused and the user would have to try again. Instead it waits, up to
/// the user's limit ([LoopMicroBolusSettings.queueSeconds]), and is sent once
/// the pod is free.
///
/// Only an AUTOMATED bolus is waited for by itself. A manual one still running
/// may mean the user tapped twice, and queueing that unasked would be a second
/// dose; it is waited for only once the user said so ([waitForManual],
/// `RunningBolusFollowPrompt`).
///
/// Waits BEFORE the dose is recorded as pending, so an app killed while waiting
/// leaves no trace of a dose that was never sent.
class MicroBolusQueue {
  const MicroBolusQueue({this.sleep = Future<void>.delayed});

  /// How the wait is spent. Injectable so tests do not wait in real time.
  final Future<void> Function(Duration) sleep;

  /// Extra time after the micro bolus should have finished, for the last pulse
  /// and for a startedAt stamped a moment before the pod accepted it.
  static const Duration settle = Duration(seconds: 3);

  /// How often the wait for a manual bolus looks whether it was stopped.
  static const Duration step = Duration(seconds: 1);

  /// Waits out a manual bolus the user chose to follow, and returns whether
  /// the new dose may go out: false when the running one was stopped
  /// meanwhile. Whoever stops a bolus is not asking for the next one.
  ///
  /// The record of a bolus that ran its course is cleared too, a moment after
  /// its end, so a missing record counts as stopped only before that end.
  Future<bool> waitForManual(PodController controller) async {
    await controller.store.reload();
    final running = controller.runningBolus;
    if (running == null || running.automated) {
      return true;
    }
    controller.notifyRunningBolusChanged();
    final wait = running.remaining(DateTime.now()) + settle;
    for (var left = wait; left > Duration.zero; left -= step) {
      await sleep(step);
      final stopped =
          controller.store.runningBolus == null &&
          !running.isFinished(DateTime.now());
      if (stopped) {
        return false;
      }
    }
    return true;
  }

  /// Waits out a running micro bolus and returns null once the pod is free, or
  /// returns the time it still has to run when that is longer than the user's
  /// limit, without waiting.
  ///
  /// The store is re-read first: the micro bolus was written by the service
  /// isolate, and this one's copy of the store cannot have seen it.
  Future<Duration?> waitFor(PodController controller) async {
    await controller.store.reload();
    final running = controller.runningBolus;
    if (running == null || !running.automated) {
      return null;
    }
    controller.notifyRunningBolusChanged();
    final remaining = running.remaining(DateTime.now());
    final limit = Duration(
      seconds: await LoopMicroBolusSettings.queueSeconds.load(),
    );
    if (remaining > limit) {
      return remaining;
    }
    await sleep(remaining + settle);
    return null;
  }
}

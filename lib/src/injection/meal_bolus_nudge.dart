import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:insulink/src/injection/pending_meal_bolus.dart';
import 'package:insulink/src/injection/photo_estimate.dart';

/// Tells the service isolate that the user is away from the app, so a
/// photographed meal still waiting for its bolus is warned about now instead of
/// after [PendingMealBolus.remindAfter] on the watchdog tick (`docs/ALARMS.md`,
/// No bolus after a meal photo). The grace exists for a user reading the
/// calculator; with the screen off or another app in front nobody is.
///
/// Sent when the app leaves the screen, and when an estimate lands while it is
/// off screen. A service that is not running drops it, as it has no tick then
/// either.
class MealBolusNudge {
  const MealBolusNudge();

  static const message = 'meal_bolus_away';

  /// Records the meal the camera just estimated and nudges the service when the
  /// app is not in front ([PendingMealBolus.photographed]).
  Future<void> photographed(PhotoEstimate estimate) async {
    await const PendingMealBolusStore().save(
      PendingMealBolus.photographed(estimate),
    );
    send();
  }

  /// Nudges the service, unless the app is on screen and in front.
  void send() {
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      return;
    }
    FlutterForegroundTask.sendDataToTask(message);
  }
}

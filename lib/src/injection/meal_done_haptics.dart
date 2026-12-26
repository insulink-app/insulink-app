import 'package:flutter/services.dart';

/// Vibrates the phone when a meal photo's analysis is done, so a user who
/// stopped watching the screen, or left the app, still notices the answer.
///
/// A real vibration through the native `VibrationPlugin`, not Flutter's
/// `HapticFeedback`: that is touch feedback on the focused window, too faint
/// to notice and silent once the app is in the background. Where the channel
/// is missing (the browser demo) the call fails and the caller ignores it.
class MealDoneHaptics {
  const MealDoneHaptics();

  static const _channel = MethodChannel('insulink/vibration');

  /// Milliseconds of pause and buzz in turn, pause first: two short buzzes
  /// and a long one.
  static const List<int> pattern = [0, 150, 120, 150, 120, 350];

  Future<void> play() => _channel.invokeMethod<void>('pattern', pattern);
}

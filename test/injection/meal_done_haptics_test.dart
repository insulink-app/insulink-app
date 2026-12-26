import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/meal_done_haptics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a finished analysis bumps the phone three times', () async {
    final feedback = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            feedback.add(call.arguments as String);
          }
          return null;
        });
    await const MealDoneHaptics().play();
    expect(
      feedback,
      List.filled(MealDoneHaptics.bumps, 'HapticFeedbackType.heavyImpact'),
    );
  });
}

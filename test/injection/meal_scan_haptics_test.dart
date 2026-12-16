import 'package:flutter/animation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/meal_scan_haptics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('clicks at each mark and bumps at the turn', () {
    final feedback = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            feedback.add(call.arguments as String);
          }
          return null;
        });
    final line = AnimationController(vsync: const TestVSync());
    final haptics = MealScanHaptics(line)..start();
    for (var step = 0; step <= 60; step++) {
      line.value = step / 60;
    }
    expect(feedback, [
      ...List.filled(
        MealScanHaptics.notches - 1,
        'HapticFeedbackType.selectionClick',
      ),
      'HapticFeedbackType.mediumImpact',
    ]);
    haptics.stop();
    line.value = 0;
    expect(feedback, hasLength(MealScanHaptics.notches));
  });
}

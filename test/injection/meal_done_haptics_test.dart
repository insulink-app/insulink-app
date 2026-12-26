import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/meal_done_haptics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a finished analysis plays its pattern on the vibrator', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('insulink/vibration'), (
          call,
        ) async {
          calls.add(call);
          return null;
        });

    await const MealDoneHaptics().play();

    expect(calls.single.method, 'pattern');
    expect(calls.single.arguments, MealDoneHaptics.pattern);
  });
}

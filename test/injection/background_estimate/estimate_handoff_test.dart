import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/background_estimate/estimate_handoff.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the service takes what the camera left, exactly once', () async {
    final photos = [
      Uint8List.fromList([1, 2, 3]),
      Uint8List.fromList([4, 5]),
    ];
    await EstimateHandoff.leave('run1', 'de', photos);

    final taken = await EstimateHandoff.take();
    expect(taken!.runId, 'run1');
    expect(taken.language, 'de');
    expect(await taken.encodedPhotos(), [
      for (final photo in photos) base64Encode(photo),
    ]);
    expect(await EstimateHandoff.take(), isNull);
  });

  test('the photos are gone once they are read or discarded', () async {
    final handoff = await EstimateHandoff.leave('run2', 'en', [
      Uint8List.fromList([7]),
    ]);
    await handoff.discard();
    expect(File(handoff.photoPaths.single).existsSync(), isFalse);
  });

  test('a record nobody can read starts no estimate', () async {
    SharedPreferences.setMockInitialValues({
      'com.pravera.flutter_foreground_task.prefs.meal_estimate_handoff': 'x',
    });
    expect(await EstimateHandoff.take(), isNull);
  });
}

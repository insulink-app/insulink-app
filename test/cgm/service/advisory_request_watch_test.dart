import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/service/advisory_request_watch.dart';

/// A tapped notification button only appends a line to the hand-off file. The
/// service must pick it up from that write, not from its next 30 s tick.
void main() {
  late Directory folder;
  late File requestFile;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('advisory_watch');
    requestFile = File('${folder.path}/requests');
  });

  tearDown(() => folder.delete(recursive: true));

  test('a request written to the file wakes the service', () async {
    final woken = Completer<void>();
    final watch = AdvisoryRequestWatch(() {
      if (!woken.isCompleted) {
        woken.complete();
      }
    }, file: requestFile);
    watch.start();
    await Future<void>.delayed(const Duration(milliseconds: 100));

    requestFile.writeAsStringSync(
      'bolus:1.5:180:1700000000000\n',
      mode: FileMode.append,
      flush: true,
    );

    await woken.future.timeout(const Duration(seconds: 5));
    await watch.stop();
  });

  test('other files in the folder do not wake it', () async {
    var wakes = 0;
    final watch = AdvisoryRequestWatch(() => wakes++, file: requestFile);
    watch.start();
    await Future<void>.delayed(const Duration(milliseconds: 100));

    File('${folder.path}/unrelated').writeAsStringSync('cache', flush: true);
    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(wakes, 0);
    await watch.stop();
  });
}

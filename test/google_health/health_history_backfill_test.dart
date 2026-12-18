import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/google_health/google_health_importer.dart';
import 'package:insulink/src/google_health/health_history_backfill.dart';

import 'scripted_importer.dart';

/// Holds data for the windows that end after [historyStart], and can fail once
/// on read number [failOnRead].
class _ScriptedSource implements HealthHistorySource {
  _ScriptedSource(this.historyStart, {this.failOnRead});

  final DateTime historyStart;
  int? failOnRead;
  final List<DateTime> windowEnds = [];

  @override
  Future<int> backfill(DateTime start, DateTime end) async {
    windowEnds.add(end);
    if (windowEnds.length == failOnRead) {
      failOnRead = null;
      throw StateError('rate limit');
    }
    return end.isAfter(historyStart) ? 3 : 0;
  }
}

HealthHistoryBackfill _backfill(
  HealthHistorySource source, {
  bool historyMissing = false,
}) => HealthHistoryBackfill(
  [source],
  importer: ScriptedImporter(
    reply: const GoogleHealthImport(GoogleHealthImportResult.success),
    historyMissing: historyMissing,
  ),
  pause: Duration.zero,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.now();
  final twoYearsBack = now.subtract(const Duration(days: 730));

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    WidgetsBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
  });

  test(
    'walks back past the regular window until the history runs dry',
    () async {
      final source = _ScriptedSource(twoYearsBack);
      await _backfill(source).run();
      final oldest = source.windowEnds.last.subtract(
        HealthHistoryBackfill.window,
      );
      expect(source.windowEnds.first.isBefore(now), isTrue);
      expect(oldest.isBefore(twoYearsBack), isTrue);
      expect(source.windowEnds.length, inInclusiveRange(30, 32));
    },
  );

  test('a finished walk is not repeated', () async {
    final source = _ScriptedSource(twoYearsBack);
    await _backfill(source).run();
    final reads = source.windowEnds.length;
    await _backfill(source).run();
    expect(source.windowEnds.length, reads);
  });

  test('without the past data grant nothing is read', () async {
    final source = _ScriptedSource(twoYearsBack);
    await _backfill(source, historyMissing: true).run();
    expect(source.windowEnds, isEmpty);
  });

  test('a failed window is read again on the next pass', () async {
    final source = _ScriptedSource(twoYearsBack, failOnRead: 4);
    await _backfill(source).run();
    expect(source.windowEnds.length, 4);
    await _backfill(source).run();
    expect(
      source.windowEnds[4].millisecondsSinceEpoch,
      source.windowEnds[3].millisecondsSinceEpoch,
    );
    final unbroken = _ScriptedSource(twoYearsBack);
    FlutterSecureStorage.setMockInitialValues({});
    await _backfill(unbroken).run();
    expect(source.windowEnds.length, unbroken.windowEnds.length + 1);
  });

  test('a pass stops while the app is off screen', () async {
    WidgetsBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.paused,
    );
    final source = _ScriptedSource(twoYearsBack);
    await _backfill(source).run();
    expect(source.windowEnds, isEmpty);
    WidgetsBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await _backfill(source).run();
    expect(source.windowEnds, isNotEmpty);
  });
}

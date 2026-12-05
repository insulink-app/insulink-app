import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/google_health/google_health_importer.dart';
import 'package:insulink/src/google_health/google_health_models.dart';
import 'package:insulink/src/google_health/google_health_state.dart';

/// Stands in for the Health Connect reader: hands out [reply], or throws when
/// [failure] is set, and counts how often it was asked.
class _ScriptedImporter implements GoogleHealthImporter {
  _ScriptedImporter({this.reply, this.failure});

  final GoogleHealthImport? reply;
  final Object? failure;
  int reads = 0;

  @override
  Future<GoogleHealthImport> import() async {
    reads++;
    if (failure != null) {
      throw failure!;
    }
    return reply!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _night = GoogleHealthDay(
  dateKey: '2026-12-04',
  restingHr: 55,
  sleepMinutes: 420,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    WidgetsBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
  });

  test('a background refresh reads nothing and stamps no throttle', () async {
    final importer = _ScriptedImporter(
      reply: const GoogleHealthImport(GoogleHealthImportResult.success),
    );
    final state = GoogleHealthState(true, [], null, null, importer: importer);
    WidgetsBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.paused,
    );
    expect(await state.refreshIfConnected(), isFalse);
    WidgetsBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    expect(await state.refreshIfConnected(), isTrue);
    expect(importer.reads, 1);
  });

  test('a failed import does not leave the state busy', () async {
    final importer = _ScriptedImporter(failure: StateError('channel down'));
    final state = GoogleHealthState(true, [], null, null, importer: importer);
    await expectLater(state.refreshIfConnected(force: true), throwsStateError);
    expect(state.busy, isFalse);
  });

  test('a read without sleep keeps the stored night', () async {
    final importer = _ScriptedImporter(
      reply: const GoogleHealthImport(
        GoogleHealthImportResult.success,
        days: [GoogleHealthDay(dateKey: '2026-12-04', restingHr: 58)],
      ),
    );
    final state = GoogleHealthState(
      true,
      [_night],
      null,
      null,
      importer: importer,
    );
    expect(await state.refreshIfConnected(force: true), isTrue);
    expect(state.archive.single.restingHr, 58);
    expect(state.archive.single.sleepMinutes, 420);
  });

  test('the account pull does not overwrite a local night', () async {
    FlutterSecureStorage.setMockInitialValues({
      'google_health.data': '{"days":[{"d":"2026-12-04","sleep":420}]}',
    });
    await GoogleHealthState.mergePersisted(const [
      GoogleHealthDay(dateKey: '2026-12-04', restingHr: 60),
    ]);
    final loaded = await GoogleHealthState.load();
    expect(loaded.archive.single.sleepMinutes, 420);
    expect(loaded.archive.single.restingHr, 60);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_schedule.dart';
import 'package:insulink/src/medication/medication_store.dart';
import 'package:insulink/src/medication/medication_sync.dart';
import 'package:insulink/src/request/sync_ledger.dart';

import '../support/http_mock.dart';
import '../support/secure_storage_mock.dart';

/// What a pull adopts and what a push sends. The account's copy replaces the
/// phone's, except where the phone holds something the account never confirmed:
/// medications from before they were synced, or a change made offline.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const store = MedicationStore();
  const sync = MedicationSync();
  const debounce = Duration(milliseconds: 3200);
  late Map<String, String> storage;

  setUp(() {
    storage = installSecureStorageMock()..['authentication_token'] = 'token';
  });
  tearDown(sync.cancel);

  Medication medication(String id) => Medication(
    id: id,
    name: 'Example $id',
    phases: [
      MedicationPhase(from: DateTime(2026, 12, 23), dose: '1', minutes: [480]),
    ],
    addedAtMs: 1,
  );

  MedicationSchedule scheduleOf(String id, int notedAtMs) => MedicationSchedule(
    [medication(id)],
    {'$id|2026-12-23|480': MedicationIntake(atMs: notedAtMs)},
  );

  FakeHttp account(List<Medication> medications, List<Object> intakes) =>
      FakeHttp({
        '/medication/find/': {
          'success': true,
          'medications': [for (final plan in medications) plan.toJson()],
          'intakes': intakes,
        },
        '/medication/sync/': {'success': true},
      });

  Map<String, Object> row(String id, int notedAtMs) => {
    'medication_id': id,
    'day': '2026-12-23',
    'minute': 480,
    'at': notedAtMs,
    'skipped': false,
  };

  test('medications from before the sync survive the first pull and are '
      'pushed up', () async {
    await store.save(scheduleOf('local', 5));
    final http = account([], []);
    await http.run(() async {
      await sync.pull(null);
      await Future<void>.delayed(debounce);
    });
    expect((await store.load()).medications.single.id, 'local');
    final pushed = http.lastTo('/medication/sync/')!;
    expect((pushed['medications'] as List).single['id'], 'local');
    expect((pushed['intakes'] as List).single, row('local', 5));
    expect(await const SyncLedger().isDirty('medication'), isFalse);
  });

  test('nothing is sent before the first pull', () async {
    await store.save(scheduleOf('local', 5));
    final http = account([], []);
    await http.run(() async {
      await sync.push();
      await Future<void>.delayed(debounce);
    });
    expect(http.sent, isEmpty);
    expect(await const SyncLedger().isDirty('medication'), isTrue);
  });

  test('a confirmed phone takes the account\'s copy as it is', () async {
    storage['medication.adopted'] = 'true';
    await store.save(scheduleOf('stale', 5));
    await account([medication('fresh')], [row('fresh', 9)]).run(
      () => sync.pull(null),
    );
    final adopted = await store.load();
    expect(adopted.medications.single.id, 'fresh');
    expect(adopted.log['fresh|2026-12-23|480']!.atMs, 9);
    expect(adopted.log, hasLength(1));
  });

  test('an unconfirmed change is merged, and wins where both differ', () async {
    storage['medication.adopted'] = 'true';
    await store.save(scheduleOf('shared', 5));
    await const SyncLedger().mark('medication');
    await account(
      [medication('shared'), medication('other')],
      [row('shared', 1), row('other', 2)],
    ).run(() => sync.pull(null));
    final merged = await store.load();
    expect(merged.medications.map((plan) => plan.id), ['shared', 'other']);
    expect(merged.log['shared|2026-12-23|480']!.atMs, 5);
    expect(merged.log['other|2026-12-23|480']!.atMs, 2);
  });

  test('a failed pull leaves the phone alone', () async {
    await store.save(scheduleOf('local', 5));
    await FakeHttp({}).run(() => sync.pull(null));
    expect((await store.load()).medications.single.id, 'local');
    expect(storage.containsKey('medication.adopted'), isFalse);
  });
}

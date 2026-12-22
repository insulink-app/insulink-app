import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/pump/loop/loop_decision.dart';
import 'package:insulink/src/pump/loop/loop_journal_sync.dart';
import 'package:insulink/src/pump/pod_store.dart';

import '../support/http_mock.dart';
import '../support/secure_storage_mock.dart';
import 'fake_secure_storage.dart';

/// The phone keeps a day of cycles; the account keeps them all. So a push
/// sends what the account has not accepted yet, oldest first, and only an
/// accepted push moves the mark and empties the stop queue.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const path = '/insulin/loop/sync/';
  final first = DateTime.fromMillisecondsSinceEpoch(1700000000000);
  final second = first.add(const Duration(minutes: 5));
  late PodStore store;

  setUp(() async {
    installSecureStorageMock()['authentication_token'] = 'token';
    final backing = <String, String>{};
    store = PodStore(FakeSecureStorage(backing), backing);
    for (final at in [first, second]) {
      await store.recordLoopCycle(
        PodLoopCycle(
          at: at,
          unitsPerHour: 1.2,
          scheduledUnitsPerHour: 0.8,
          reason: LoopReason.correcting,
          delivered: true,
          mgdl: 180,
        ),
      );
    }
    await store.stopLoop(PodLoopStop.podUnreachable, at: second);
  });

  test('an accepted push is not sent again', () async {
    final http = FakeHttp({
      path: {'success': true},
    });
    await http.run(() async {
      await const LoopJournalSync().push(store);
      await const LoopJournalSync().push(store);
    });

    final body = http.sent.single.body;
    expect(
      [for (final cycle in body['cycles']) cycle['at']],
      [first.millisecondsSinceEpoch, second.millisecondsSinceEpoch],
    );
    expect(body['cycles'].first['mgdl'], 180);
    expect(body['stops'], [
      {'at': second.millisecondsSinceEpoch, 'cause': 'podUnreachable'},
    ]);
    expect(store.unpushedLoopCycles, isEmpty);
    expect(store.pendingLoopStops, isEmpty);
  });

  test('a refused push keeps everything for the next poll', () async {
    await FakeHttp({}).run(() => const LoopJournalSync().push(store));

    expect(store.unpushedLoopCycles.length, 2);
    expect(store.pendingLoopStops.single.cause, PodLoopStop.podUnreachable);
  });
}

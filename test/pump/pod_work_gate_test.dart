import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/pump/service/pod_work_gate.dart';

/// The service's pod work must never overlap: a notification dose waiting on a
/// poll that outlasts the tick, and two runs of it started by a watch event and
/// a tick, each put two sessions on the one pod before the gate.
void main() {
  test('a second holder waits for the first to finish', () async {
    final gate = PodWorkGate();
    final firstDone = Completer<void>();
    final order = <String>[];

    final first = gate.hold(() async {
      order.add('first starts');
      await firstDone.future;
      order.add('first ends');
    });
    final second = gate.hold(() async => order.add('second runs'));
    await pumpEventQueue();

    expect(gate.isHeld, isTrue);
    expect(order, ['first starts']);
    firstDone.complete();
    await Future.wait([first, second]);

    expect(order, ['first starts', 'first ends', 'second runs']);
    expect(gate.isHeld, isFalse);
  });

  test('waiters woken by one release still run one at a time', () async {
    final gate = PodWorkGate();
    final release = Completer<void>();
    var running = 0;
    var mostAtOnce = 0;

    Future<void> work() async {
      running++;
      mostAtOnce = running > mostAtOnce ? running : mostAtOnce;
      await pumpEventQueue();
      running--;
    }

    final holders = [
      gate.hold(() => release.future),
      gate.hold(work),
      gate.hold(work),
      gate.hold(work),
    ];
    release.complete();
    await Future.wait(holders);

    expect(mostAtOnce, 1);
  });

  test('a throwing holder releases the gate', () async {
    final gate = PodWorkGate();

    await expectLater(
      gate.hold<void>(() async => throw StateError('link down')),
      throwsStateError,
    );

    expect(gate.isHeld, isFalse);
    expect(await gate.hold(() async => 7), 7);
  });
}

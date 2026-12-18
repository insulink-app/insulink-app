import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/service/alarms.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_check.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_settings.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_shade.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_start.dart';
import 'package:insulink/src/pump/loop/loop_glucose.dart';

import '../../pump/loop_input.dart';
import '../../support/secure_storage_mock.dart';

class _RecordingAlarms extends Fake implements G7AlarmManager {
  final List<bool> early = [];
  final List<DateTime> waits = [];
  int cleared = 0;

  @override
  Future<void> notifyEatNow(LoopGlucose glucose, {required bool early}) async {
    this.early.add(early);
  }

  @override
  Future<void> notifyEatWait(EatTimer timer, DateTime now) async {
    waits.add(timer.eatAt);
  }

  @override
  Future<void> clearEatTimer() async {
    cleared++;
  }
}

/// Records what the UI sends the service isolate.
List<Object?> _installServiceMessages() {
  final sent = <Object?>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('flutter_foreground_task/methods'),
        (call) async {
          sent.add(call.arguments);
          return null;
        },
      );
  return sent;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const store = EatTimerStore();
  final now = DateTime(2026, 12, 17, 12);
  late _RecordingAlarms alarms;
  late EatTimerCheck check;
  late List<Object?> sent;

  setUp(() {
    installSecureStorageMock();
    sent = _installServiceMessages();
    alarms = _RecordingAlarms();
    check = EatTimerCheck(
      alarms,
      readGlucose: () async => glucoseAt(now, mgdl: 150),
    );
  });

  Future<void> tick(DateTime at, {int mgdl = 150, double trend = 0}) =>
      EatTimerCheck(
        alarms,
        readGlucose: () async =>
            glucoseAt(at, mgdl: mgdl, trendPerMinute: trend),
      ).tick(at);

  EatTimerStart start({double carbs = 50, int mgdl = 150}) => EatTimerStart(
    carbs: carbs,
    fat: 0,
    mealKey: 1765972800000,
    readGlucose: () => glucoseAt(DateTime.now(), mgdl: mgdl),
  );

  test('says once that the wait is up', () async {
    await store.save(EatTimer(eatAt: now.add(const Duration(minutes: 10))));

    await tick(now);
    expect(alarms.early, isEmpty);

    await tick(now.add(const Duration(minutes: 10)));
    await tick(now.add(const Duration(minutes: 11)));
    expect(alarms.early, [false]);

    await tick(now.add(const Duration(minutes: 26)));
    expect(await store.load(), isNull);
  });

  test('a drop ends the wait at once', () async {
    await store.save(EatTimer(eatAt: now.add(const Duration(minutes: 10))));

    await tick(now, trend: -1.4);

    expect(alarms.early, [true]);
    expect((await store.load())!.eatAt, now);
  });

  test('posts the wait once and withdraws it when it was ended', () async {
    final eatAt = now.add(const Duration(minutes: 10));
    await store.save(EatTimer(eatAt: eatAt));

    await check.tick(now);
    await check.tick(now.add(const Duration(seconds: 30)));
    expect(alarms.waits, [eatAt]);

    await store.clear();
    await check.tick(now.add(const Duration(minutes: 1)));
    await check.tick(now.add(const Duration(minutes: 2)));
    expect(alarms.cleared, 1);
  });

  test('starts only when switched on, and only for a meal', () async {
    await start().begin();
    expect(await store.load(), isNull);

    await EatTimerSettings.enabled.save(true);
    await start(carbs: 0).begin();
    expect(await store.load(), isNull);

    await start().begin();
    final timer = (await store.load())!;
    expect(timer.isWaiting(DateTime.now()), isTrue);
    expect(timer.mealKey, 1765972800000);
    expect(sent, [EatTimerShade.message]);
  });

  test('no wait shows nothing, and ends the last meal\'s timer', () async {
    await EatTimerSettings.enabled.save(true);
    await store.save(EatTimer(eatAt: now.add(const Duration(minutes: 10))));

    await start(mgdl: 90).begin();

    expect(await store.load(), isNull);
    expect(sent, isEmpty);
  });

  test('the record keeps the meal key, and reads one without it', () {
    final timer = EatTimer(eatAt: now, mealKey: 1765972800000);

    final read = EatTimer.parse(timer.announcedAt(now).encode())!;
    final old = EatTimer.parse('{"eat_at":${now.millisecondsSinceEpoch}}')!;

    expect(read.mealKey, 1765972800000);
    expect(read.announced, isTrue);
    expect(old.mealKey, isNull);
    expect(old.eatAt, now);
  });

  test('a malformed record reads as none', () {
    expect(EatTimer.parse('{}'), isNull);
    expect(EatTimer.parse('nonsense'), isNull);
  });
}

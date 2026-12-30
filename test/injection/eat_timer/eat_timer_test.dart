import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/account_event_log.dart';
import 'package:insulink/src/cgm/service/alarms.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_check.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_journal.dart';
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

/// Keeps what would go to the account's event log, as `type value detail`.
class _RecordingLog extends Fake implements AccountEventLog {
  final List<String> events = [];

  @override
  Future<void> record(String type, {int? value, String? detail}) async {
    events.add([type, ?value, ?detail].join(' '));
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
  late _RecordingLog log;
  late EatTimerCheck check;
  late List<Object?> sent;

  setUp(() {
    installSecureStorageMock();
    sent = _installServiceMessages();
    alarms = _RecordingAlarms();
    log = _RecordingLog();
    check = EatTimerCheck(
      alarms,
      readGlucose: () async => glucoseAt(now, mgdl: 150),
      journal: EatTimerJournal(log),
    );
  });

  Future<void> tick(DateTime at, {int mgdl = 150, double trend = 0}) =>
      EatTimerCheck(
        alarms,
        readGlucose: () async =>
            glucoseAt(at, mgdl: mgdl, trendPerMinute: trend),
        journal: EatTimerJournal(log),
      ).tick(at);

  EatTimerStart start({double carbs = 50, int mgdl = 150, String? barredBy}) =>
      EatTimerStart(
        carbs: carbs,
        fat: 0,
        mealKey: 1765972800000,
        barredBy: barredBy,
        readGlucose: () => glucoseAt(DateTime.now(), mgdl: mgdl),
        journal: EatTimerJournal(log),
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

  test('a wait is logged with what it was sized from', () async {
    await EatTimerSettings.enabled.save(true);

    await start(mgdl: 120).begin();

    expect(log.events, [
      'eat_wait 9 glucose=120,trend=0.0,carbs=50,fat=0,low=70,longest=15,'
          'meal=1765972800000',
    ]);
  });

  test('a meal without a wait is logged with the reason', () async {
    await EatTimerSettings.enabled.save(true);

    await start(mgdl: 90).begin();
    await start(carbs: 12).begin();

    expect(log.events, [
      'eat_wait_skipped below_floor,glucose=90,trend=0.0,carbs=50,fat=0,'
          'low=70,longest=15,meal=1765972800000',
      'eat_wait_skipped small_meal,glucose=150,trend=0.0,carbs=12,fat=0,'
          'low=70,longest=15,meal=1765972800000',
    ]);
  });

  test('a barred meal is logged and leaves a running timer alone', () async {
    await EatTimerSettings.enabled.save(true);
    final running = EatTimer(eatAt: now.add(const Duration(minutes: 10)));
    await store.save(running);

    await start(barredBy: 'split').begin();

    expect((await store.load())!.eatAt, running.eatAt);
    expect(log.events.single, startsWith('eat_wait_skipped split,glucose=150'));
    expect(sent, isEmpty);
  });

  test('the next meal ends a running timer in the log', () async {
    await EatTimerSettings.enabled.save(true);
    await start().begin();
    log.events.clear();

    await start(mgdl: 90).begin();

    expect(log.events.first, 'eat_wait_ended 0 replaced,meal=1765972800000');
    expect(log.events.last, startsWith('eat_wait_skipped below_floor'));
  });

  test('eat now and an unanswered timer are logged with the minutes', () async {
    await store.save(
      EatTimer(
        eatAt: now.add(const Duration(minutes: 10)),
        startedAt: now,
        mealKey: 7,
      ),
    );

    await tick(now.add(const Duration(minutes: 4)), mgdl: 96, trend: -1.4);
    await tick(now.add(const Duration(minutes: 20)));

    expect(log.events, [
      'eat_now 4 early,glucose=96,trend=-1.4,meal=7',
      'eat_wait_ended 20 unanswered,meal=7',
    ]);
  });

  test('a record keeps when the wait began', () {
    final timer = EatTimer(
      eatAt: now.add(const Duration(minutes: 12)),
      startedAt: now,
    );

    final read = EatTimer.parse(timer.announcedAt(now).encode())!;

    expect(read.startedAt, now);
    expect(timer.plannedMinutes, 12);
    expect(EatTimer.parse('{"eat_at":0}')!.minutesSinceStart(now), isNull);
  });

  test('a malformed record reads as none', () {
    expect(EatTimer.parse('{}'), isNull);
    expect(EatTimer.parse('nonsense'), isNull);
  });
}

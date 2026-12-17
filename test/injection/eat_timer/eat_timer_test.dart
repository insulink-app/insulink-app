import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/service/alarms.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_check.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_settings.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_start.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/overview/eat_timer_card.dart';
import 'package:insulink/src/pump/loop/loop_glucose.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../../pump/loop_input.dart';
import '../../support/locale_pump.dart';
import '../../support/secure_storage_mock.dart';

class _RecordingAlarms extends Fake implements G7AlarmManager {
  final List<bool> early = [];

  @override
  Future<void> notifyEatNow(LoopGlucose glucose, {required bool early}) async {
    this.early.add(early);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const store = EatTimerStore();
  final now = DateTime(2026, 12, 17, 12);
  late _RecordingAlarms alarms;

  setUp(() {
    installSecureStorageMock();
    alarms = _RecordingAlarms();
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

  test('starts only when switched on, and only for a meal', () async {
    await start().begin();
    expect(await store.load(), isNull);

    await EatTimerSettings.enabled.save(true);
    await start(carbs: 0).begin();
    expect(await store.load(), isNull);

    await start().begin();
    expect((await store.load())!.isWaiting(DateTime.now()), isTrue);
  });

  test('a low reading says eat now without a wait', () async {
    await EatTimerSettings.enabled.save(true);

    await start(mgdl: 90).begin();

    expect((await store.load())!.announced, isTrue);
  });

  test('a malformed record reads as none', () {
    expect(EatTimer.parse('{}'), isNull);
    expect(EatTimer.parse('nonsense'), isNull);
  });

  testWidgets('the card counts down and goes away on a tap', (tester) async {
    await store.save(
      EatTimer(eatAt: DateTime.now().add(const Duration(minutes: 9))),
    );
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: const Scaffold(body: EatTimerCard()),
      ),
    );
    await settleLocalized(tester);
    await tester.pump();
    expect(find.text('9 min until you eat'), findsOneWidget);

    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();

    expect(find.byType(TextButton), findsNothing);
    expect(await store.load(), isNull);
  });
}

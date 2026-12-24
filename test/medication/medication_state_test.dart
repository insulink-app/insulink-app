import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_notification_tap.dart';
import 'package:insulink/src/medication/medication_reminder.dart';
import 'package:insulink/src/medication/medication_state.dart';
import 'package:insulink/src/medication/medication_taken_inbox.dart';
import 'package:insulink/src/request/sync_ledger.dart';

import '../support/secure_storage_mock.dart';

/// Stands in for Android's scheduler: what is planned, and what was cancelled.
class _Scheduler {
  final Map<int, Map<Object?, Object?>> planned = {};
  final List<int> cancelled = [];
  int scheduleCalls = 0;

  void install() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dexterous.com/flutter/local_notifications'),
          _answer,
        );
  }

  Future<Object?> _answer(MethodCall call) async {
    switch (call.method) {
      case 'zonedSchedule':
        final arguments = call.arguments as Map<Object?, Object?>;
        planned[arguments['id']! as int] = arguments;
        scheduleCalls++;
      case 'cancel':
        final id = (call.arguments as Map)['id'] as int;
        planned.remove(id);
        cancelled.add(id);
      case 'pendingNotificationRequests':
        return [
          for (final entry in planned.values)
            {
              for (final key in const ['id', 'title', 'body', 'payload'])
                key: entry[key],
            },
        ];
      case 'canScheduleExactNotifications':
        return true;
    }
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Scheduler scheduler;
  late Directory folder;
  late MedicationTakenInbox inbox;
  late MedicationState state;

  setUp(() async {
    installSecureStorageMock();
    scheduler = _Scheduler()..install();
    folder = Directory.systemTemp.createTempSync('medication_test');
    inbox = MedicationTakenInbox('${folder.path}/inbox.log');
    state = MedicationState(inbox: inbox);
  });

  tearDown(() => folder.deleteSync(recursive: true));

  /// One dose a day at midnight, due by whenever the test runs.
  Medication atMidnight() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Medication(
      id: 'one',
      name: 'Example',
      phases: [
        MedicationPhase(from: today, dose: '10 mg', minutes: const [0]),
      ],
      addedAtMs: today.millisecondsSinceEpoch,
    );
  }

  MedicationDose todaysDose() => state.schedule.dosesOn(DateTime.now()).single;

  test(
    'saving plans two weeks, and reading again plans nothing twice',
    () async {
      await state.save(atMidnight());
      expect(scheduler.planned, hasLength(13));
      expect(scheduler.scheduleCalls, 13);
      await state.reload();
      expect(scheduler.scheduleCalls, 13);
    },
  );

  test('ticking a dose takes its reminder out of the shade', () async {
    await state.save(atMidnight());
    final dose = todaysDose();
    await state.note([dose], const MedicationIntake(atMs: 1));
    expect(scheduler.cancelled, contains(MedicationReminder([dose]).id));
    final reread = MedicationState(inbox: inbox);
    await reread.reload();
    expect(reread.schedule.dosesOn(DateTime.now()).single.intake!.atMs, 1);
  });

  test('quick ticks show at once and are all kept', () async {
    await state.save(atMidnight());
    final dose = todaysDose();
    final first = state.note([dose], const MedicationIntake(atMs: 1));
    expect(todaysDose().isOpen, isFalse);
    final reading = state.reload();
    final second = state.note([dose], const MedicationIntake(atMs: 2));
    await Future.wait([first, reading, second]);
    expect(todaysDose().intake!.atMs, 2);
    await state.reload();
    expect(todaysDose().intake!.atMs, 2);
  });

  test('a change before the first read keeps what was stored', () async {
    await state.save(atMidnight());
    final fresh = MedicationState(inbox: inbox);
    await fresh.note([todaysDose()], const MedicationIntake(atMs: 1));
    expect(fresh.active, hasLength(1));
  });

  test('wiping leaves nothing behind for a later change to store', () async {
    await state.save(atMidnight());
    await state.note([todaysDose()], const MedicationIntake(atMs: 1));
    await state.wipe();
    await state.reload();
    expect(state.schedule.medications, isEmpty);
    expect(state.schedule.log, isEmpty);
    expect(scheduler.planned, isEmpty);
  });

  test('a change is queued for the account, a sign-out wipe is not', () async {
    const ledger = SyncLedger();
    await state.save(atMidnight());
    expect(await ledger.isDirty('medication'), isTrue);
    await ledger.clear('medication');
    await state.wipe();
    expect(await ledger.isDirty('medication'), isFalse);
  });

  test('stopping cancels every reminder still planned', () async {
    await state.save(atMidnight());
    await state.save(atMidnight().stopped(DateTime.now()));
    expect(scheduler.planned, isEmpty);
    expect(state.stopped, hasLength(1));
  });

  test('"Taken" on the reminder is booked on the next read', () async {
    await state.save(atMidnight());
    final handled = MedicationNotificationTap(
      NotificationResponse(
        notificationResponseType:
            NotificationResponseType.selectedNotificationAction,
        actionId: MedicationReminder.takenAction,
        payload: MedicationReminder([todaysDose()]).payload(inbox.path),
      ),
    ).handle();
    expect(handled, isTrue);
    expect(todaysDose().isOpen, isTrue);
    await state.reload();
    expect(todaysDose().statusAt(DateTime.now()), DoseStatus.taken);
    expect(inbox.read(), isEmpty);
  });

  test('the answer given in the app beats a tap on the reminder', () async {
    await state.save(atMidnight());
    inbox.record([todaysDose().key], DateTime.now());
    await state.note([
      todaysDose(),
    ], const MedicationIntake(atMs: 1, skipped: true));
    await state.reload();
    expect(todaysDose().intake!.skipped, isTrue);
  });

  test('another notification is left to its own feature', () {
    const response = NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      payload: 'training\n/tmp/file',
    );
    expect(const MedicationNotificationTap(response).handle(), isFalse);
  });
}

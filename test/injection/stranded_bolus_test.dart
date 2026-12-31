import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/bolus_delivery.dart';
import 'package:insulink/src/injection/bolus_dispatcher.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';
import 'package:insulink/src/nutrition/meal/meal_store.dart';
import 'package:insulink/src/pump/pod_running_bolus.dart';
import 'package:insulink/src/pump/pod_store.dart';
import 'package:insulink/src/pump/protocol/pod_bolus_command.dart';
import 'package:insulink/src/pump/protocol/pod_definitions.dart';
import 'package:insulink/src/pump/protocol/pod_responses.dart';

import '../pump/bolus_delivery_test.dart'
    show ScriptedPodController, hex, statusBody;
import '../pump/fake_secure_storage.dart';
import '../support/secure_storage_mock.dart';

/// The app resolving a pending bolus as stranded must leave the service's own
/// dose alone: reporting a live notification dose as lost, and noting it as
/// possibly given, counted the same insulin twice once the service confirmed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, String> backing;
  late PodStore serviceStore;
  late PodStore appStore;
  late BolusDispatcher dispatcher;
  late MealState meals;

  setUp(() async {
    installSecureStorageMock();
    backing = <String, String>{};
    serviceStore = PodStore(FakeSecureStorage(backing), <String, String>{});
    await serviceStore.savePairing(
      uniqueId: 4242,
      longTermKey: hex('00112233445566778899aabbccddeeff'),
      lotNumber: 1,
      podSequenceNumber: 2,
      activatedAt: DateTime.now(),
    );
    appStore = PodStore(FakeSecureStorage(backing), Map.of(backing));
    meals = MealState(const MealStore(), []);
    dispatcher = BolusDispatcher(
      controller: ScriptedPodController(
        store: appStore,
        reply: (_) => throw Exception('not used'),
      ),
      meals: meals,
    );
  });

  PodRunningBolus pendingFrom(DateTime startedAt) => PodRunningBolus(
    startedAt: startedAt,
    pulses: 40,
    eighthSecondsBetweenPulses: 16,
  );

  Future<void> resolveAfterAppSaw() async {
    await appStore.reload();
    await dispatcher.resolveStranded();
    await serviceStore.reload();
  }

  test('a dose the service is sending is left to the service', () async {
    await serviceStore.startPendingBolus(
      pendingFrom(DateTime.now()),
      byService: true,
    );

    await resolveAfterAppSaw();

    expect(serviceStore.pendingBolus, isNotNull);
    expect(serviceStore.unconfirmedBoluses, isEmpty);
    expect(dispatcher.failure, isNull);
  });

  test('a service dose past the grace is resolved as stranded', () async {
    await serviceStore.startPendingBolus(
      pendingFrom(
        DateTime.now().subtract(
          BolusDispatcher.serviceSendGrace + const Duration(minutes: 1),
        ),
      ),
      byService: true,
    );

    await resolveAfterAppSaw();

    expect(serviceStore.pendingBolus, isNull);
    expect(serviceStore.unconfirmedBoluses, hasLength(1));
    expect(dispatcher.failure?.detailKey, 'pump.bolus.stranded');
  });

  test('the app\'s own pending dose is still resolved', () async {
    await serviceStore.startPendingBolus(pendingFrom(DateTime.now()));

    await resolveAfterAppSaw();

    expect(serviceStore.pendingBolus, isNull);
    expect(dispatcher.failure?.status, BolusDeliveryStatus.unknown);
  });

  /// The incident: the app was closed right after the pod confirmed the dose,
  /// before it reached the meal. The restart noted the confirmed dose as
  /// possibly given, the meal stayed at 0 U and the pump's list showed the
  /// bolus twice.
  test(
    'a dose the pod confirmed before the app died lands on its meal',
    () async {
      final sentAt = DateTime.now().subtract(const Duration(seconds: 5));
      final pending = pendingFrom(sentAt);
      await meals.addMeal(
        Meal(
          time: sentAt.subtract(const Duration(seconds: 3)),
          carbs: 60,
          glucoseMgdl: 110,
          bolus: 0,
          entries: const [],
          deliveredByPump: true,
        ),
      );
      await serviceStore.startPendingBolus(pending);
      await serviceStore.recordDelivery(
        PodDelivery(
          at: DateTime.now(),
          units: pending.programmedUnits,
          kind: PodDeliveryKind.bolus,
          source: PodDeliverySource.app,
        ),
      );

      await resolveAfterAppSaw();

      expect(serviceStore.pendingBolus, isNull);
      expect(serviceStore.unconfirmedBoluses, isEmpty);
      expect(dispatcher.failure, isNull);
      expect(meals.meals.single.bolus, pending.programmedUnits);
    },
  );

  test(
    'a confirmed dose with no meal left is kept for the insulin on board',
    () async {
      final pending = pendingFrom(
        DateTime.now().subtract(const Duration(seconds: 5)),
      );
      await serviceStore.startPendingBolus(pending);
      await serviceStore.recordDelivery(
        PodDelivery(
          at: DateTime.now(),
          units: pending.programmedUnits,
          kind: PodDeliveryKind.bolus,
        ),
      );

      await resolveAfterAppSaw();

      expect(serviceStore.unconfirmedBoluses, hasLength(1));
      expect(dispatcher.failure, isNull);
    },
  );

  test('a record the service already answered is not resolved', () async {
    await serviceStore.startPendingBolus(pendingFrom(DateTime.now()));
    await appStore.reload();
    await serviceStore.clearPendingBolus();

    await dispatcher.resolveStranded();
    await serviceStore.reload();

    expect(serviceStore.unconfirmedBoluses, isEmpty);
    expect(dispatcher.failure, isNull);
  });

  test('a service delivery marks its pending record as its own', () async {
    bool? markedWhileSending;
    final controller = ScriptedPodController(
      store: serviceStore,
      reply: (amount) {
        markedWhileSending = serviceStore.pendingBolusByService;
        return PodStatusResponse(
          statusBody(
            delivery: PodDeliveryStatus.bolusAndBasalActive,
            bolusPulsesRemaining: amount.pulses,
          ),
        );
      },
    );

    final outcome = await BolusDelivery(
      controller: controller,
      maxBolusUnits: 10,
      maxUnitsPerHour: 10,
      byService: true,
    ).deliver(PodBolusAmount.pulseUnits * 20, deliveredLastHour: 0);

    expect(outcome.isDelivered, isTrue);
    expect(markedWhileSending, isTrue);
    expect(serviceStore.pendingBolus, isNull);
  });
}

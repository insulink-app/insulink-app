import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/pump/pod_activation_controller.dart';
import 'package:insulink/src/pump/pod_store.dart';
import 'package:insulink/src/pump/protocol/pod_activation_state.dart';

import '../support/secure_storage_mock.dart';
import 'fake_secure_storage.dart';

/// Which prompts the activation wizard still puts in front of the user.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  installSecureStorageMock();

  late PodStore store;

  PodActivationController wizard() => PodActivationController(
    store: store,
    confirmCannulaInsertion: () async => true,
  );

  setUp(() {
    final backing = <String, String>{};
    store = PodStore(FakeSecureStorage(backing), backing);
  });

  group('the fingerprint is asked only while the cannula still has to go in', () {
    for (final step in [
      PodActivationStep.primed,
      PodActivationStep.basalSet,
      PodActivationStep.lifecycleAlertsSet,
    ]) {
      test('asked at ${step.name}', () async {
        await store.saveActivationStep(step.name);
        expect(wizard().needsCannulaConfirmation, isTrue);
      });
    }

    /// The needle is already in. Asking again would read as though it were
    /// about to go in a second time.
    test('not asked once the insertion has gone out', () async {
      await store.saveActivationStep(PodActivationStep.insertingCannula.name);
      expect(wizard().needsCannulaConfirmation, isFalse);
    });
  });

  group('the wizard closes by itself only when there is nothing to read', () {
    test('a running pod with no trouble closes', () async {
      await store.saveActivationStep(PodActivationStep.running.name);
      final controller = wizard()..restoreStage();
      expect(controller.finishedCleanly, isTrue);
    });

    test('a pod that is not running yet stays', () async {
      await store.saveActivationStep(PodActivationStep.primed.name);
      final controller = wizard()..restoreStage();
      expect(controller.finishedCleanly, isFalse);
    });

    /// A refusal has to be read, so the wizard stays on screen for it.
    test('a failed attempt stays', () async {
      await store.saveActivationStep(PodActivationStep.insertingCannula.name);
      final controller = wizard();
      await controller.discardAttempt();
      expect(controller.failure, isNotNull);
      expect(controller.finishedCleanly, isFalse);
    });
  });
}

import 'package:insulink/src/pump/loop/loop_switch.dart';
import 'package:insulink/src/pump/pod_backup_restore.dart';
import 'package:insulink/src/pump/pod_controller.dart';
import 'package:insulink/src/pump/pump_sync.dart';

/// Takes over the pod the account holds: its credentials, then the current
/// basal schedule, then the automation if it was on
/// ([LoopSwitch.resumeAfterRestore]). One place, because the order is a dose.
///
/// The caller makes sure no account settings wait for confirmation: the
/// schedule is one of them, and the pod would get the default profile instead.
class PodRestoreAdoption {
  const PodRestoreAdoption(this.controller);

  final PodController controller;

  Future<void> run(PodRestore offer) async {
    await PodBackupRestore(controller.store).restoreFromBackend(offer);
    await controller.adoptRestoredPod();
    await LoopSwitch(controller).resumeAfterRestore();
  }
}

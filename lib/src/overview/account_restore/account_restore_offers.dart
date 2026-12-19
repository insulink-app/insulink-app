import 'package:flutter/material.dart';
import 'package:insulink/src/cgm/cgm_controller.dart';
import 'package:insulink/src/cgm/sensor_restore_set.dart';
import 'package:insulink/src/google_health/health_restore_wish.dart';
import 'package:insulink/src/profile/remote_review/remote_settings_review.dart';
import 'package:insulink/src/pump/pod_backup_restore.dart';
import 'package:insulink/src/pump/pod_controller.dart';
import 'package:insulink/src/pump/pump_sync.dart';
import 'package:provider/provider.dart';

/// Everything the account holds that this phone has not taken over yet:
/// settings waiting for confirmation, the running sensor, the pod on the body
/// and the Google Health connection. What a reinstalled app starts with.
class AccountRestoreOffers {
  const AccountRestoreOffers({
    this.settings = const [],
    this.sensors,
    this.pod,
    this.health = false,
  });

  final List<RemoteSettingsGroup> settings;
  final SensorRestoreSet? sensors;
  final PodRestore? pod;
  final bool health;

  /// The two account reads go out together, before the first await.
  static Future<AccountRestoreOffers> load(BuildContext context) async {
    final sensors = context.read<CgmController>().availableBackendSensors(
      context,
    );
    final pod = PodBackupRestore(
      context.read<PodController>().store,
    ).availableBackendPod(context);
    return AccountRestoreOffers(
      settings: await const RemoteSettingsReview().groups(),
      sensors: await sensors,
      pod: await pod,
      health: await const HealthRestoreWish().isOpen(),
    );
  }

  /// The locale keys of what is on offer, in the order it is taken over.
  /// Settings come first: the pod gets the basal profile that is among them.
  List<String> get itemKeys => [
    if (settings.isNotEmpty) 'overview.restore_all.item.settings',
    if (sensors != null) 'overview.restore_all.item.sensor',
    if (pod != null) 'overview.restore_all.item.pod',
    if (health) 'overview.restore_all.item.health',
  ];

  /// One box for all of it is worth it from two offers on.
  bool get isSeveral => itemKeys.length > 1;
}

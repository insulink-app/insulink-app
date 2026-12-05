import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

import '../../base/ink_dialog.dart';
import '../../base/list_row.dart';
import '../../cgm/cgm_connection.dart';
import '../../cgm/cgm_controller.dart';
import '../../cgm/sensor_slot.dart';
import '../../localization/locales.dart';
import '../../profile/glucose/profile_glucose_state.dart';
import '../../profile/security/profile_security_state.dart';

/// One sensor held next to the primary: its type, its last value or warm-up,
/// a tap to make it the main sensor, and its own stop button that leaves every
/// other sensor alone (`docs/MULTI_SENSOR.md`).
class SensorCompanionRow extends StatelessWidget {
  const SensorCompanionRow({
    super.key,
    required this.controller,
    required this.slot,
  });

  final CgmController controller;
  final SensorSlot slot;

  @override
  Widget build(BuildContext context) {
    return ListRow(
      icon: PhosphorIconsBold.drop,
      title: Locales.string(context, _typeKey),
      subtitle: _status(context),
      onTap: () => _confirmPrimary(context),
      trailing: _stopButton(context),
    );
  }

  String get _typeKey => slot.type == SensorType.abbottLibre3
      ? 'sensor.type.libre3'
      : 'sensor.type.g7';

  /// The last value, or what the sensor is waiting for, plus the takeover note.
  String _status(BuildContext context) {
    final fleet = controller.fleet;
    final mgdl = fleet?.latestMgdl(slot);
    final state = mgdl != null
        ? context.watch<ProfileGlucoseState>().formatWithUnit(mgdl)
        : Locales.string(
            context,
            fleet?.warmingUp(slot) ?? false
                ? 'sensor.companions.warming_up'
                : 'sensor.companions.waiting',
          );
    if (!slot.takeover) {
      return state;
    }
    return '$state, ${Locales.string(context, 'sensor.companions.takes_over')}';
  }

  Widget _stopButton(BuildContext context) {
    final label = Locales.string(context, 'sensor.companions.stop');
    return Semantics(
      label: label,
      button: true,
      child: IconButton(
        tooltip: label,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        icon: const Icon(PhosphorIconsBold.linkBreak),
        onPressed: () => _confirmStop(context),
      ),
    );
  }

  void _confirmPrimary(BuildContext context) {
    InkDialog(
      icon: PhosphorIconsBold.star,
      titleKey: 'sensor.companions.make_primary_title',
      messageKey: 'sensor.companions.make_primary_body',
      actionKey: 'sensor.companions.make_primary_confirm',
      cancelKey: 'alert.cancel',
      onAction: () => controller.makePrimary(slot.key),
    ).show(context);
  }

  void _confirmStop(BuildContext context) {
    InkDialog(
      icon: PhosphorIconsBold.warning,
      tone: InkDialogTone.danger,
      titleKey: 'sensor.companions.stop_title',
      messageKey: 'sensor.companions.stop_body',
      actionKey: 'sensor.control.stop_sensor_confirm',
      cancelKey: 'alert.cancel',
      onAction: () => _authThenStop(context),
    ).show(context);
  }

  /// Stopping deletes the sensor's key and history, so it asks for the same
  /// fingerprint as stopping the primary does.
  Future<void> _authThenStop(BuildContext context) async {
    final confirmed = await ProfileSecurityState().confirm(
      GuardedAction.sensor,
      Locales.string(context, 'sensor.control.forget_auth_reason'),
      allowDeviceCredential: true,
    );
    if (confirmed) {
      await controller.stopCompanion(slot.key);
    }
  }
}

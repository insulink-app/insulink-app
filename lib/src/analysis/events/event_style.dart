import 'package:flutter/material.dart';
import 'package:insulink/src/theme/glucose_colors.dart';
import 'package:insulink/src/theme/status_colors.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// The icon + colour for an event type. Unknown types fall back to a neutral
/// dot so a future event slug still renders.
class EventStyle {
  const EventStyle(this.icon, this.color);
  final IconData icon;
  final Color color;

  /// Insulin is not arriving, or nobody knows whether it did.
  static const _dangerTypes = {
    'bolus_failed',
    'bolus_unconfirmed',
    'pod_alarm',
    'pod_delivery_stopped',
    'pod_expired',
    'pump_command_failed',
    'pump_command_unconfirmed',
    'notification_action_failed',
    'pre_bolus_unmatched',
  };

  /// Something to act on soon, or a protection that was switched off.
  static const _warningTypes = {
    'pod_expiry_soon',
    'pod_reservoir_low',
    'pod_unreachable',
    'loop_stopped',
    'loop_blocked',
    'meal_bolus_missing',
    'sensor_stuck',
    'band_battery_low',
    'sensor_expiry_soon',
    'split_bolus_stopped',
    'notification_action_expired',
    'silent_mode',
    'eat_now',
  };

  static EventStyle of(String type, BuildContext context) {
    final colors = Theme.of(context).extension<GlucoseColors>()!;
    final scheme = Theme.of(context).colorScheme;
    if (_dangerTypes.contains(type)) {
      return EventStyle(PhosphorIconsFill.warningOctagon, context.danger);
    }
    if (_warningTypes.contains(type)) {
      return EventStyle(PhosphorIconsBold.warning, context.warning);
    }
    switch (type) {
      case 'glucose_low':
      case 'glucose_low_urgent':
        return EventStyle(PhosphorIconsBold.arrowDown, colors.low);
      case 'forecast_low':
        return EventStyle(PhosphorIconsBold.trendDown, colors.low);
      case 'glucose_high':
      case 'glucose_high_urgent':
        return EventStyle(PhosphorIconsBold.arrowUp, colors.high);
      case 'forecast_high':
        return EventStyle(PhosphorIconsBold.trendUp, colors.high);
      case 'signal_loss':
        return EventStyle(PhosphorIconsBold.wifiSlash, scheme.onSurfaceVariant);
      case 'new_sensor':
        return EventStyle(PhosphorIconsBold.plusCircle, colors.inRange);
      case 'sensor_stopped':
        return EventStyle(PhosphorIconsBold.stopCircle, scheme.onSurface);
      default:
        return EventStyle(PhosphorIconsFill.circle, scheme.onSurface);
    }
  }
}

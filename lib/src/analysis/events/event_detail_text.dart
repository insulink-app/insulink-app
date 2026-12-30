import 'package:flutter/widgets.dart';
import 'package:insulink/src/cgm/cgm_store.dart';
import 'package:insulink/src/cgm/event_facts.dart';
import 'package:insulink/src/cgm/protocol/device_info.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/glucose/profile_glucose_state.dart';
import 'package:insulink/src/sport/sport_format.dart';

/// The second line of an event row: what the event's number and detail mean
/// for its type, in the user's language and glucose unit. Null when the type
/// carries neither. The value and detail of each type are in `docs/EVENTS.md`.
/// Of a detail that carries facts only the slug is shown ([EventFacts]).
class EventDetailText {
  const EventDetailText(this.event, this.glucose);

  final LoggedEvent event;
  final ProfileGlucoseState glucose;

  static const _glucoseTypes = {
    'forecast_low',
    'forecast_high',
    'sensor_stuck',
  };
  static const _unitTypes = {
    'bolus_failed',
    'bolus_unconfirmed',
    'pod_reservoir_low',
    'pre_bolus_offered',
    'pre_bolus_unmatched',
  };
  static const _minuteTypes = {
    'pod_expiry_soon',
    'pod_unreachable',
    'sensor_expiry_soon',
    'eat_wait',
  };

  /// Each detail slug's sentence or label, by event type.
  static const _detailPrefix = {
    'loop_stopped': 'pump.loop.stopped.',
    'loop_blocked': 'pump.loop.blocked.',
    'loop_mode': 'pump.loop.mode.',
    'split_bolus_stopped': 'alarm.split_bolus.',
    'silent_mode': 'profile.silent.mode.',
    'eat_now': 'analysis.events.eat_now.',
    'eat_wait_skipped': 'analysis.events.eat_wait_skipped.',
    'pump_command_failed': 'analysis.events.type.',
    'pump_command_unconfirmed': 'analysis.events.type.',
  };

  /// [PodAlarmKind] names to the sentence the pod alarm notification uses.
  static const _podAlarmKeys = {
    'occlusion': 'occlusion',
    'emptyReservoir': 'empty',
    'expired': 'expired',
    'infusionError': 'infusion',
    'escalatedAlert': 'alert',
    'communication': 'communication',
  };

  String? text(BuildContext context) {
    final type = event.type;
    final value = event.value;
    final detail = EventFacts.parse(event.detail).slug;
    if (type.startsWith('glucose_') || _glucoseTypes.contains(type)) {
      return value == null ? null : _glucoseText(value);
    }
    if (_unitTypes.contains(type) && value != null) {
      return _fill(context, 'pump.bolus.units', [_units(value)]);
    }
    if (_minuteTypes.contains(type) && value != null) {
      return _fill(context, 'analysis.events.detail.minutes', ['$value']);
    }
    return _composite(context, type, value, detail);
  }

  /// The types whose line is built from both parts or from a lookup.
  String? _composite(
    BuildContext context,
    String type,
    int? value,
    String? detail,
  ) {
    final prefix = _detailPrefix[type];
    if (prefix != null && detail != null) {
      return Locales.string(context, '$prefix$detail');
    }
    if (type == 'eat_wait_ended' && detail != null) {
      return _fill(context, 'analysis.events.eat_wait_ended.$detail', [
        '${value ?? 0}',
      ]);
    }
    if (type == 'pod_alarm' && detail != null) {
      final suffix = _podAlarmKeys[detail] ?? 'fault';
      return Locales.string(context, 'alarm.pod.alarm.$suffix');
    }
    if (type == 'temp_basal_set' && value != null) {
      return _fill(context, 'analysis.events.detail.rate', [
        _units(value),
        detail ?? '',
      ]);
    }
    if (type == 'meal_bolus_missing' && value != null) {
      return _fill(context, 'analysis.events.detail.meal', [
        detail ?? '',
        _units(value),
      ]);
    }
    if (type == 'band_battery_low' && value != null) {
      return _fill(context, 'analysis.events.detail.percent', ['$value']);
    }
    if (type == 'sensor_state' && value != null) {
      return _sensorState(context, value, detail);
    }
    return null;
  }

  /// A G7 status byte by name; any other sensor's byte as hex, since its
  /// meaning is that sensor's own.
  String _sensorState(BuildContext context, int state, String? sensor) {
    final key = sensor == 'dexcom_g7' ? g7AlgorithmStateKey(state) : null;
    return key != null
        ? Locales.string(context, key)
        : '0x${state.toRadixString(16)}';
  }

  String _units(int hundredths) => sportDecimal(hundredths / 100, 2);

  String _fill(BuildContext context, String key, List<String> parts) {
    var text = Locales.string(context, key);
    for (final part in parts) {
      text = text.replaceFirst('#', part);
    }
    return text;
  }

  /// A glucose value in the user's display unit (e.g. "62 mg/dL").
  String _glucoseText(int mgdl) {
    final shown = glucose.unit == GlucoseUnit.mmol
        ? sportDecimal(glucose.toDisplay(mgdl), 1)
        : '$mgdl';
    return '$shown ${glucose.unit.label}';
  }
}

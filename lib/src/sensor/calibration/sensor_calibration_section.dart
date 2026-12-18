import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/list_row.dart';
import 'package:insulink/src/base/section_header.dart';
import 'package:insulink/src/cgm/calibration/calibration_record.dart';
import 'package:insulink/src/cgm/cgm_connection.dart';
import 'package:insulink/src/cgm/cgm_controller.dart';
import 'package:insulink/src/cgm/protocol/calibration_bounds.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/glucose/profile_glucose_state.dart';
import 'package:insulink/src/sensor/calibration/calibration_progress.dart';
import 'package:insulink/src/sensor/calibration/calibration_sheet.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

/// The calibration row on the sensor page, Dexcom G7 only: opens the entry
/// sheet, then carries the status of the last entry in its subtitle. Dimmed
/// with a short reason while the sensor takes no calibration or is still busy
/// with one (`docs/CALIBRATION.md`).
class SensorCalibrationSection extends StatelessWidget {
  const SensorCalibrationSection({super.key, required this.controller});

  final CgmController controller;

  CalibrationRecord? get _record => controller.calibration;

  bool get _permitted => controller.info.calibrationsPermitted != false;

  /// The sensor is still processing a calibration, whoever entered it.
  bool get _sensorBusy =>
      controller.info.calibrationProcessing ==
      G7CalibrationProcessing.inProgress;

  @override
  Widget build(BuildContext context) {
    if (controller.sensorType != SensorType.dexcomG7 || !controller.hasSensor) {
      return const SizedBox.shrink();
    }
    final progress = _progress;
    final enabled = _permitted && !_sensorBusy && (progress?.finished ?? true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: SectionHeader(titleKey: 'sensor.calibration._'),
        ),
        InkPanel.list(rows: [_row(context, progress, enabled)]),
      ],
    );
  }

  CalibrationProgress? get _progress {
    final record = _record;
    if (record == null) {
      return null;
    }
    return CalibrationProgress(
      record: record,
      info: controller.info,
      now: DateTime.now(),
    );
  }

  Widget _row(
    BuildContext context,
    CalibrationProgress? progress,
    bool enabled,
  ) => Opacity(
    opacity: enabled ? 1 : 0.45,
    child: ListRow(
      icon: PhosphorIconsBold.drop,
      title: Locales.string(context, 'sensor.calibration.action'),
      subtitle: _subtitle(context, progress),
      tone: ListRowTone.neutral,
      onTap: enabled ? () => showCalibrationSheet(context, controller) : null,
      trailing: progress != null && progress.finished
          ? _DismissCalibrationButton(controller: controller)
          : null,
    ),
  );

  String _subtitle(BuildContext context, CalibrationProgress? progress) {
    if (progress != null) {
      return _status(context, progress);
    }
    return Locales.string(context, _idleKey);
  }

  String get _idleKey {
    if (!_permitted) {
      return 'sensor.calibration.not_permitted';
    }
    return _sensorBusy ? 'sensor.calibration.busy' : 'sensor.calibration.hint';
  }

  /// "112 mg/dL: waiting…", with the sensor's reason after a rejection.
  String _status(BuildContext context, CalibrationProgress progress) {
    final record = progress.record;
    final value = context.watch<ProfileGlucoseState>().formatWithUnit(
      record.glucoseMgdl,
    );
    final status = Locales.string(context, progress.labelKey, params: [value]);
    final refusal = record.refusal;
    if (progress.phase != CalibrationPhase.rejected || refusal == null) {
      return status;
    }
    return '$status ${Locales.string(context, refusal.localeKey)}';
  }
}

/// Takes a finished calibration's status off the row.
class _DismissCalibrationButton extends StatelessWidget {
  const _DismissCalibrationButton({required this.controller});

  final CgmController controller;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: Locales.string(context, 'sensor.calibration.dismiss'),
      excludeSemantics: true,
      child: IconButton(
        icon: const Icon(PhosphorIconsBold.x, size: 18),
        onPressed: controller.dismissCalibration,
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:insulink/src/base/ink_sheet.dart';
import 'package:insulink/src/base/notice_banner.dart';
import 'package:insulink/src/cgm/cgm_controller.dart';
import 'package:insulink/src/cgm/protocol/calibration.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/glucose/profile_glucose_state.dart';
import 'package:insulink/src/profile/security/profile_security_state.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

/// Opens the sheet that takes a fingerstick value for the G7.
Future<void> showCalibrationSheet(
  BuildContext context,
  CgmController controller,
) => showInkSheet(
  context: context,
  builder: (_) => CalibrationSheet(controller: controller),
);

/// One field in the user's unit, the warning that a calibration stays in the
/// sensor, and the button that leaves the value for the sensor's next connect.
/// The value counts as measured when it is saved (`docs/CALIBRATION.md`).
class CalibrationSheet extends StatefulWidget {
  const CalibrationSheet({super.key, required this.controller});

  final CgmController controller;

  @override
  State<CalibrationSheet> createState() => _CalibrationSheetState();
}

class _CalibrationSheetState extends State<CalibrationSheet> {
  final _field = TextEditingController();

  @override
  void initState() {
    super.initState();
    _field.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  /// The typed value in mg/dL when it lies in the range the sensor takes.
  int? _mgdl(ProfileGlucoseState glucose) {
    final typed = double.tryParse(_field.text.replaceAll(',', '.'));
    if (typed == null) {
      return null;
    }
    final mgdl = glucose.toMgdl(typed);
    final inRange =
        mgdl >= G7CalibrateRequest.minMgdl &&
        mgdl <= G7CalibrateRequest.maxMgdl;
    return inRange ? mgdl : null;
  }

  /// Asks for the same fingerprint as forgetting the sensor: both change the
  /// sensor for good.
  Future<void> _submit(int mgdl) async {
    final confirmed = await ProfileSecurityState().confirm(
      GuardedAction.sensor,
      Locales.string(context, 'sensor.calibration.auth_reason'),
      allowDeviceCredential: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    await widget.controller.calibrate(mgdl);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final glucose = context.watch<ProfileGlucoseState>();
    final mgdl = _mgdl(glucose);
    return InkSheet(
      titleKey: 'sensor.calibration.action',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const NoticeBanner(
            icon: PhosphorIconsFill.warning,
            tone: NoticeTone.warning,
            child: LocaleText('sensor.calibration.warning'),
          ),
          const SizedBox(height: InkSpace.panelMargin),
          _valueField(context, glucose),
          const SizedBox(height: InkSpace.panelMargin),
          LocaleText(
            'sensor.calibration.delivery',
            style: TextStyle(color: context.ink.muted),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: mgdl == null ? null : () => _submit(mgdl),
            child: const LocaleText('sensor.calibration.submit'),
          ),
        ],
      ),
    );
  }

  Widget _valueField(BuildContext context, ProfileGlucoseState glucose) {
    final range = Locales.string(
      context,
      'sensor.calibration.range',
      params: [
        glucose.format(G7CalibrateRequest.minMgdl),
        glucose.format(G7CalibrateRequest.maxMgdl),
      ],
    );
    return TextField(
      controller: _field,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      decoration: InputDecoration(
        labelText: Locales.string(context, 'sensor.calibration.field'),
        suffixText: glucose.unit.label,
        helperText: range,
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/calibration/calibration_record.dart';
import 'package:insulink/src/cgm/cgm_connection.dart';
import 'package:insulink/src/cgm/cgm_controller.dart';
import 'package:insulink/src/cgm/protocol/device_info.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/glucose/profile_glucose_state.dart';
import 'package:insulink/src/profile/security/profile_security_state.dart';
import 'package:insulink/src/sensor/control/sensor_session_controls.dart';
import 'package:insulink/src/theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// A controller with a fixed sensor and calibration, and no service behind it.
class CalibratingController extends CgmController {
  CalibratingController({
    this.type = SensorType.dexcomG7,
    G7DeviceInfo? info,
    this.record,
  }) : _info = info ?? (G7DeviceInfo()..calibrationsPermitted = true);

  final SensorType type;
  final G7DeviceInfo _info;
  final CalibrationRecord? record;
  final List<int> calibrated = [];

  @override
  SensorType get sensorType => type;

  @override
  bool get hasSensor => true;

  @override
  G7DeviceInfo get info => _info;

  @override
  CalibrationRecord? get calibration => record;

  @override
  Future<void> calibrate(int mgdl) async => calibrated.add(mgdl);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpSection(
    WidgetTester tester,
    CalibratingController controller, {
    GlucoseUnit unit = GlucoseUnit.mgdl,
  }) async {
    installSecureStorageMock()[GuardedAction.sensor.storageKey] = 'false';
    await Locales.init(['en']);
    await tester.pumpWidget(
      ChangeNotifierProvider<ProfileGlucoseState>(
        create: (_) => ProfileGlucoseState(
          unit: unit,
          targetLow: 70,
          targetHigh: 180,
          urgentLow: 55,
          low: 70,
          high: 180,
          urgentHigh: 250,
        ),
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: Locales.delegates,
          supportedLocales: Locales.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SensorSessionControls(controller: controller),
            ),
          ),
        ),
      ),
    );
    await settleLocalized(tester);
  }

  testWidgets('a G7 offers calibration, a Libre 3 does not', (tester) async {
    await pumpSection(tester, CalibratingController());
    expect(find.text('Calibrate'), findsOneWidget);
    expect(find.text('Stop sensor'), findsOneWidget);
    await pumpSection(
      tester,
      CalibratingController(type: SensorType.abbottLibre3),
    );
    expect(find.text('Calibrate'), findsNothing);
  });

  testWidgets('a sensor that takes none says so and stays shut', (
    tester,
  ) async {
    final info = G7DeviceInfo()..calibrationsPermitted = false;
    await pumpSection(tester, CalibratingController(info: info));
    expect(find.textContaining('does not accept'), findsOneWidget);
    await tester.tap(find.text('Calibrate'));
    await tester.pumpAndSettle();
    expect(find.textContaining('stays in the sensor'), findsNothing);
  });

  testWidgets('a waiting entry shows its value and status', (tester) async {
    final record = CalibrationRecord(
      sensorKey: 'AA:BB',
      glucoseMgdl: 120,
      takenAt: DateTime.now(),
    );
    await pumpSection(tester, CalibratingController(record: record));
    expect(find.textContaining('120 mg/dL: waiting'), findsOneWidget);
  });

  testWidgets('the sheet warns, then sends a mmol/L value as mg/dL', (
    tester,
  ) async {
    final controller = CalibratingController();
    await pumpSection(tester, controller, unit: GlucoseUnit.mmol);
    await tester.tap(find.text('Calibrate'));
    await tester.pumpAndSettle();
    expect(find.textContaining('stays in the sensor'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '30');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Calibrate'));
    await tester.pumpAndSettle();
    expect(controller.calibrated, isEmpty);
    await tester.enterText(find.byType(TextField), '6,7');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Calibrate'));
    await tester.pumpAndSettle();
    expect(controller.calibrated, [121]);
  });
}

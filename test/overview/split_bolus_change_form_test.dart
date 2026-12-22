import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/overview/split_bolus_change_form.dart';
import 'package:insulink/src/pump/split_bolus.dart';
import 'package:insulink/src/pump/split_bolus_change.dart';
import 'package:insulink/src/theme/app_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// The change sheet's controls: they fit a narrow phone, hand every step back
/// to the sheet, and say when the amount is above what was confirmed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 11, 9, 18, 5);

  SplitBolusChange runningChange() => SplitBolusChange.of(
    SplitBolusPlan.spread(
      40,
      over: const Duration(minutes: 60),
      from: DateTime(2026, 11, 9, 18),
      mealKey: 7,
    ),
    now: now,
    maxBolusUnits: 10,
  );

  Future<List<SplitBolusChange>> pumpForm(
    WidgetTester tester,
    SplitBolusChange change,
  ) async {
    final changes = <SplitBolusChange>[];
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: Scaffold(
          body: SplitBolusChangeForm(change: change, onChanged: changes.add),
        ),
      ),
    );
    await settleLocalized(tester);
    return changes;
  }

  testWidgets('fits a narrow phone and hands each step to the sheet', (
    tester,
  ) async {
    final changes = await pumpForm(tester, runningChange());

    await tester.tap(find.byIcon(PhosphorIconsBold.plus));
    await tester.tap(find.byIcon(PhosphorIconsBold.minus));

    expect(tester.takeException(), isNull);
    expect(changes.map((change) => change.pulses), [41, 39]);
  });

  testWidgets('a step at the limit is switched off', (tester) async {
    final single = SplitBolusChange.of(
      SplitBolusPlan.spread(
        1,
        over: const Duration(minutes: 30),
        from: DateTime(2026, 11, 9, 18),
        mealKey: 7,
      ),
      now: now,
      maxBolusUnits: 10,
    );
    final changes = await pumpForm(tester, single);

    await tester.tap(find.byIcon(PhosphorIconsBold.minus));

    expect(changes, isEmpty);
  });
}

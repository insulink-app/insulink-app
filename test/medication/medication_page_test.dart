import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_due_card.dart';
import 'package:insulink/src/medication/medication_page.dart';
import 'package:insulink/src/medication/medication_state.dart';
import 'package:insulink/src/theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

void main() {
  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    installSecureStorageMock();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/permissions/methods'),
          (call) async => call.method == 'requestPermissions'
              ? {for (final permission in call.arguments as List) permission: 1}
              : 1,
        );
  });

  Future<MedicationState> pumpPage(
    WidgetTester tester,
    Widget page, {
    bool planned = true,
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final state = MedicationState();
    await tester.runAsync(state.reload);
    if (planned) {
      await tester.runAsync(
        () => state.save(
          Medication(
            id: 'one',
            name: 'Example',
            phases: [
              MedicationPhase(from: today, dose: '10 mg', minutes: const [0]),
            ],
            addedAtMs: today.millisecondsSinceEpoch,
            remind: false,
          ),
        ),
      );
    }
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: Locales.delegates,
          supportedLocales: Locales.supportedLocales,
          home: Scaffold(body: page),
        ),
      ),
    );
    await settleLocalized(tester);
    return state;
  }

  testWidgets('the pocket ticks a dose and opens it again', (tester) async {
    await pumpPage(tester, const MedicationPage());
    expect(find.text('0 of 1 taken'), findsOneWidget);
    final tick = find.bySemanticsLabel('Taken: Example 10 mg');
    await tester.tap(tick);
    await settleLocalized(tester);
    expect(find.text('1 of 1 taken'), findsOneWidget);
    await tester.tap(tick);
    await settleLocalized(tester);
    expect(find.text('0 of 1 taken'), findsOneWidget);
  });

  testWidgets('the overview card goes once its dose is taken', (tester) async {
    await pumpPage(tester, const MedicationDueCard());
    expect(find.text('Example 10 mg'), findsOneWidget);
    await tester.tap(find.text('Taken'));
    await settleLocalized(tester);
    expect(find.text('Example 10 mg'), findsNothing);
  });

  testWidgets('saving needs a name and a dose', (tester) async {
    final state = await pumpPage(
      tester,
      const MedicationPage(),
      planned: false,
    );
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Save');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextField).first, 'Example');
    await tester.enterText(find.byType(TextField).last, '10 mg');
    await tester.pump();
    await tester.ensureVisible(save);
    await tester.tap(save);
    await settleLocalized(tester);
    expect(state.active.single.phases.single.dose, '10 mg');
  });
}

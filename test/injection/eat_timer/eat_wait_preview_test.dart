import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_settings.dart';
import 'package:insulink/src/injection/eat_timer/eat_wait_preview.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../../pump/loop_input.dart';
import '../../support/locale_pump.dart';
import '../../support/secure_storage_mock.dart';

/// The bolus page says the wait the timer will count down, and only where the
/// timer would start.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(installSecureStorageMock);

  Future<void> pumpPreview(
    WidgetTester tester, {
    bool enabled = true,
    bool applies = true,
    double carbs = 50,
  }) async {
    await EatTimerSettings.enabled.save(enabled);
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: Scaffold(
          body: EatWaitPreview(
            carbs: carbs,
            fat: 5,
            applies: applies,
            readGlucose: () => glucoseAt(DateTime.now(), mgdl: 160),
          ),
        ),
      ),
    );
    await settleLocalized(tester);
  }

  testWidgets('says the wait before the bolus goes out', (tester) async {
    await pumpPreview(tester);
    expect(
      find.text('After this bolus, wait 15 min before eating'),
      findsOneWidget,
    );
  });

  testWidgets('says nothing where no timer would start', (tester) async {
    await pumpPreview(tester, applies: false);
    expect(find.textContaining('before eating'), findsNothing);
  });

  testWidgets('says nothing for a snack', (tester) async {
    await pumpPreview(tester, carbs: 12);
    expect(find.textContaining('before eating'), findsNothing);
  });

  testWidgets('says nothing with the eat timer off', (tester) async {
    await pumpPreview(tester, enabled: false);
    expect(find.textContaining('before eating'), findsNothing);
  });
}

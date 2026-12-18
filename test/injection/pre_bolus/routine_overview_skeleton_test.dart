import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview_skeleton.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../../support/locale_pump.dart';
import '../../support/secure_storage_mock.dart';

/// Settling at all proves no pulse ticks while the system asks for no motion.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('stands in for the list and holds still without motion', (
    tester,
  ) async {
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: SingleChildScrollView(child: RoutineOverviewSkeleton()),
          ),
        ),
      ),
    );
    await settleLocalized(tester);

    expect(find.bySemanticsLabel('Looking for routines'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(RoutineOverviewSkeleton),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview_skeleton.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../../support/locale_pump.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('stands in for the list and holds still without motion', (
    tester,
  ) async {
    await Locales.init(['en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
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
    expect(find.byType(FadeTransition), findsNothing);
  });
}

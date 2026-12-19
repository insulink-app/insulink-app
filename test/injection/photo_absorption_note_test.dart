import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/photo_absorption.dart';
import 'package:insulink/src/injection/photo_absorption_note.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// The note is one verdict line plus the model's reason: a split is named
/// only when the meal carries one, and a missing reason leaves no empty row.
void main() {
  Future<void> show(WidgetTester tester, PhotoAbsorption absorption) async {
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: Scaffold(body: PhotoAbsorptionNote(absorption: absorption)),
      ),
    );
    await settleLocalized(tester);
  }

  testWidgets('a slow meal names its split and the reason', (tester) async {
    await show(
      tester,
      const PhotoAbsorption(
        speed: PhotoAbsorptionSpeed.slow,
        nowPercent: 50,
        overMinutes: 90,
        reason: 'Cheese and dough.',
      ),
    );

    expect(
      find.text('Absorbed slowly: 50 % now, the rest over 90 min'),
      findsOneWidget,
    );
    expect(find.text('Cheese and dough.'), findsOneWidget);
  });

  testWidgets('a fast meal gets everything at once, no empty reason', (
    tester,
  ) async {
    await show(
      tester,
      const PhotoAbsorption(
        speed: PhotoAbsorptionSpeed.fast,
        nowPercent: 100,
        overMinutes: 0,
      ),
    );

    expect(
      find.text('Absorbed fast: all of the insulin at once'),
      findsOneWidget,
    );
    expect(find.byType(Text), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/injection_split_bolus.dart';
import 'package:insulink/src/injection/slow_meal.dart';
import 'package:insulink/src/injection/split_bolus_choice.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// The hint at the split bolus shows where it can still be acted on, and never
/// touches the choice itself.
void main() {
  Future<void> show(
    WidgetTester tester, {
    bool available = true,
    bool enabled = false,
    bool slowMeal = true,
  }) async {
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: Scaffold(
          body: InjectionSplitBolus(
            available: available,
            choice: SplitBolusChoice(enabled: enabled),
            bolus: 8,
            slowMeal: slowMeal,
            onChanged: (_) => fail('the hint must not change the split'),
          ),
        ),
      ),
    );
    await settleLocalized(tester);
  }

  final hint = find.textContaining('Large or fatty meal');

  test('a meal is slow from 90 g carbs or 30 g fat', () {
    expect(const SlowMeal(carbs: 89, fat: 29).isSlow, isFalse);
    expect(const SlowMeal(carbs: 90, fat: 0).isSlow, isTrue);
    expect(const SlowMeal(carbs: 20, fat: 30).isSlow, isTrue);
  });

  testWidgets('a slow meal shows the hint', (tester) async {
    await show(tester);
    expect(hint, findsOneWidget);
  });

  testWidgets('any other meal shows none', (tester) async {
    await show(tester, slowMeal: false);
    expect(hint, findsNothing);
  });

  testWidgets('no hint once the split is on', (tester) async {
    await show(tester, enabled: true);
    expect(hint, findsNothing);
  });

  testWidgets('no hint where a split is impossible', (tester) async {
    await show(tester, available: false);
    expect(hint, findsNothing);
  });
}

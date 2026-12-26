import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_entry_nutrients_sheet.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// The sheet names the food over its portion and origin, and only a list that
/// can lose the food gets the remove button, which closes the sheet first.
void main() {
  const bread = MealEntry(
    name: 'Mischbrot',
    unit: 'g',
    amount: 45,
    carbs: 19,
    protein: 3,
    fat: 0.5,
    kcal: 95,
  );

  Future<void> open(WidgetTester tester, {VoidCallback? onRemove}) async {
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showMealEntryNutrients(
                context,
                bread,
                (_) {},
                sourceKey: 'injection.photo.source.estimate',
                onRemove: onRemove,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await settleLocalized(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the food shows its portion, origin and nutrients', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('Mischbrot'), findsOneWidget);
    expect(find.text('45 g · estimated'), findsOneWidget);
    expect(find.text('19 g'), findsOneWidget);
    expect(find.text('95 kcal'), findsOneWidget);
    expect(find.text('Remove'), findsNothing);
  });

  testWidgets('remove closes the sheet and reports the food gone', (
    tester,
  ) async {
    var removed = 0;
    await open(tester, onRemove: () => removed += 1);

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(removed, 1);
    expect(find.text('Mischbrot'), findsNothing);
  });
}

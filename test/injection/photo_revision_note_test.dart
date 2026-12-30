import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/photo_revision.dart';
import 'package:insulink/src/injection/photo_revision_note.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// The note names the earlier meal, what is still to arrive of the difference
/// and what the choice does in grams; what was counted is said only once it is.
void main() {
  PhotoRevision revision({double carbs = 68}) => PhotoRevision(
    mealKey: DateTime.now()
        .subtract(const Duration(minutes: 30))
        .millisecondsSinceEpoch,
    name: 'Toast',
    loggedCarbs: 48,
    carbs: carbs,
    reason: 'The pack reads 34 g a slice.',
  );

  Future<List<bool>> show(
    WidgetTester tester,
    PhotoRevision revision, {
    bool counted = false,
  }) async {
    final choices = <bool>[];
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: Scaffold(
          body: PhotoRevisionNote(
            revision: revision,
            counted: counted,
            onChanged: choices.add,
          ),
        ),
      ),
    );
    await settleLocalized(tester);
    return choices;
  }

  testWidgets('more than logged offers the grams still to arrive', (
    tester,
  ) async {
    final choices = await show(tester, revision());

    expect(find.textContaining('had about 68 g of carbs, not 48 g.'), findsOne);
    expect(find.text('The pack reads 34 g a slice.'), findsOneWidget);
    expect(find.text('15 g of that are still to arrive.'), findsOneWidget);
    expect(find.textContaining('Counted in the suggested bolus'), findsNothing);

    await tester.tap(find.text('Count 15 g in'));
    expect(choices, [true]);
  });

  testWidgets('less than logged offers to take the grams off', (tester) async {
    await show(tester, revision(carbs: 28), counted: true);

    expect(find.text('15 g of that will not arrive after all.'), findsOne);
    expect(find.text('Take 15 g off'), findsOneWidget);
    expect(
      find.text(
        'Counted in the suggested bolus. '
        'Confirming corrects the earlier meal to 28 g.',
      ),
      findsOneWidget,
    );
  });
}

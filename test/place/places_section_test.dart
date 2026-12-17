import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/named_place.dart';
import 'package:insulink/src/place/place_editor_page.dart';
import 'package:insulink/src/place/place_history.dart';
import 'package:insulink/src/place/places_section.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// A suggestion only needs a name, and then it is one of the user's places.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const home = GeoPlace(50.2, 7.2);
  const work = GeoPlace(50.3, 7.3);

  PlaceStay stay(GeoPlace place, int daysAgo, int from, int to) {
    final today = DateTime.now();
    DateTime at(int hour) =>
        DateTime(today.year, today.month, today.day - daysAgo, hour);
    return PlaceStay(
      place,
      at(from).millisecondsSinceEpoch,
      at(to).millisecondsSinceEpoch,
    );
  }

  testWidgets('naming a suggestion makes it a place', (tester) async {
    installSecureStorageMock();
    const history = PlaceHistoryStore();
    await history.save(
      PlaceHistory([
        for (var daysAgo = 5; daysAgo > 0; daysAgo--) ...[
          stay(home, daysAgo, 0, 7),
          stay(work, daysAgo, 9, 12),
        ],
      ]),
    );
    await history.markBackfilled();
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: const Scaffold(
          body: SingleChildScrollView(child: PlacesSection()),
        ),
      ),
    );
    await settleLocalized(tester);

    expect(find.text('Probably your home'), findsOneWidget);
    expect(find.text('Your places'), findsNothing);

    await tester.tap(find.textContaining('km from home'));
    await tester.pumpAndSettle();

    final save = find.widgetWithText(FilledButton, 'Save');
    expect(find.byType(PlaceEditorPage), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'Office');
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('Office'), findsOneWidget);
    expect(find.text('Radius 150 m'), findsOneWidget);
    expect(find.textContaining('km from home'), findsNothing);
    expect((await const NamedPlaceStore().load()).all.single.name, 'Office');
  });
}

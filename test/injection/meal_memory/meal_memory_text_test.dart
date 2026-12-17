import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/localization/locales.dart';

import '../../support/locale_pump.dart';
import '../../support/secure_storage_mock.dart';

/// Five numbers in one sentence: each has to land in its own place.
void main() {
  testWidgets('the note puts every number where it belongs', (tester) async {
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: Builder(
          builder: (context) => Text(
            Locales.string(
              context,
              'injection.memory.glucose',
              params: ['120', '200', '60', '90', '180'],
            ),
          ),
        ),
      ),
    );
    await settleLocalized(tester);
    expect(
      find.text(
        'Glucose then: 120 at the start, at most 200 after 60 min, '
        'lowest 90 (180 min observed)',
      ),
      findsOneWidget,
    );
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/localization/locales.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// A text marks its values either as `#`, `##`, `###` or as a plain `#` each.
/// Both have to show every value: the split bolus once read "4 U now, U spread
/// over min".
void main() {
  testWidgets('every value lands in its place in both notations', (
    tester,
  ) async {
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    late BuildContext inside;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: Builder(
          builder: (context) {
            inside = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await settleLocalized(tester);
    String text(String key, List<String> params) =>
        Locales.string(inside, key, params: params);

    expect(
      text('injection.split.summary', ['4.00', '3.50', '60']),
      '4.00 U now, 3.50 U spread over 60 min',
    );
    expect(text('pump.bolus.progress', ['1.5', '4']), '1.5 of 4 U');
    expect(text('injection.photo.limit_wait', ['2', '5']), '2 h 5 min');
  });
}

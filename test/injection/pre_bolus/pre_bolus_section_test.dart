import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/pre_bolus_settings.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/notifications/notification_threshold_card.dart';
import 'package:insulink/src/profile/profile_topic_page.dart';
import 'package:insulink/src/profile/profile_topics.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../../support/locale_pump.dart';
import '../../support/secure_storage_mock.dart';

/// The page is the one place the whole feature is switched off from.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('has its own topic with every setting and one switch', (
    tester,
  ) async {
    final backing = installSecureStorageMock();
    const titleKey = 'profile.pre_bolus';
    const catalog = ProfileTopicCatalog();
    final topic = catalog.all.singleWhere((one) => one.titleKey == titleKey);
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: ProfileTopicPage(
          titleKey: titleKey,
          infoKey: catalog.infoFor(titleKey),
          children: topic.children(),
        ),
      ),
    );
    await settleLocalized(tester);

    expect(find.text('Meal patterns and pre-bolus'), findsOneWidget);
    expect(
      find.byType(NotificationThresholdCard),
      findsNWidgets(PreBolusSettings.thresholds.length),
    );
    expect(await PreBolusSettings.enabled.load(), isFalse);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(backing[PreBolusSettings.enabled.storageKey], 'true');
  });
}

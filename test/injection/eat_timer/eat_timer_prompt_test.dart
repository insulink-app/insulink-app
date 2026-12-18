import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/base/ink_dialog.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_prompt.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../../support/locale_pump.dart';
import '../../support/secure_storage_mock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final navigatorKey = GlobalKey<NavigatorState>();
  final timer = EatTimer(
    eatAt: DateTime.now().add(const Duration(minutes: 12)),
  );

  setUp(installSecureStorageMock);

  Future<void> pumpApp(WidgetTester tester) async {
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: const Scaffold(),
      ),
    );
    await settleLocalized(tester);
  }

  testWidgets('says the wait while the app is in front', (tester) async {
    await pumpApp(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    EatTimerPrompt(navigatorKey.currentState).show(timer);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Wait 12 min before eating'), findsOneWidget);
  });

  testWidgets('leaves it to the notification in the background', (
    tester,
  ) async {
    await pumpApp(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);

    EatTimerPrompt(navigatorKey.currentState).show(timer);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byType(InkDialog), findsNothing);
  });
}

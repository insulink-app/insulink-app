import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_shade.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_detail_sheet.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';
import 'package:insulink/src/nutrition/meal/meal_store.dart';
import 'package:insulink/src/overview/eat_timer_card.dart';
import 'package:insulink/src/theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// Records the notifications the card takes off the shade.
List<int> _installCancelRecorder() {
  final cancelled = <int>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async {
          if (call.method == 'cancel') {
            cancelled.add((call.arguments as Map)['id'] as int);
          }
          return null;
        },
      );
  return cancelled;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const store = EatTimerStore();
  final meal = Meal(
    time: DateTime(2026, 12, 17, 12),
    carbs: 60,
    glucoseMgdl: 150,
    bolus: 6,
    entries: const [],
  );
  late List<int> cancelled;

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    installSecureStorageMock();
    cancelled = _installCancelRecorder();
  });

  Future<void> pumpCard(WidgetTester tester, {int? mealKey}) async {
    await store.save(
      EatTimer(
        eatAt: DateTime.now().add(const Duration(minutes: 9)),
        mealKey: mealKey,
      ),
    );
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => MealState(const MealStore(), [meal]),
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: Locales.delegates,
          supportedLocales: Locales.supportedLocales,
          home: const Scaffold(body: EatTimerCard()),
        ),
      ),
    );
    await settleLocalized(tester);
    await tester.pump();
  }

  testWidgets('counts down and goes away with its notification', (
    tester,
  ) async {
    await pumpCard(tester);
    expect(find.text('9 min to go'), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.byType(FilledButton), findsNothing);
    expect(await store.load(), isNull);
    expect(cancelled, [EatTimerShade.notificationId]);
  });

  testWidgets('a tap opens the meal waited for', (tester) async {
    await pumpCard(tester, mealKey: meal.logKey);
    expect(find.text('60 g Carbs'), findsOneWidget);

    await tester.tap(find.text('9 min to go'));
    await tester.pumpAndSettle();

    expect(find.byType(MealDetailSheet), findsOneWidget);
  });

  testWidgets('a record without a meal opens nothing', (tester) async {
    await pumpCard(tester);

    await tester.tap(find.text('9 min to go'));
    await tester.pumpAndSettle();

    expect(find.byType(MealDetailSheet), findsNothing);
  });
}

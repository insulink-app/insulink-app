import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/eating_log.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/place/place_history.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview_section.dart';
import 'package:insulink/src/injection/pre_bolus/routine_row.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../../support/locale_pump.dart';
import '../../support/secure_storage_mock.dart';

/// The page shows what the offer would act on, and says why when it shows
/// nothing.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const home = GeoPlace(50.2, 7.2);
  const office = GeoPlace(50.22, 7.23);
  const lead = Duration(minutes: 20);

  /// 2026-12-18 is a Friday.
  final friday = DateTime(2026, 12, 18, 9);

  PlaceStay stay(GeoPlace place, DateTime from, DateTime to) =>
      PlaceStay(place, from.millisecondsSinceEpoch, to.millisecondsSinceEpoch);

  group('found from the histories', () {
    final overview = RoutineOverview.from(
      places: PlaceHistory([
        for (final day in [10, 11, 14, 15, 16, 17]) ...[
          stay(home, DateTime(2026, 12, day), DateTime(2026, 12, day, 8)),
          stay(office, DateTime(2026, 12, day, 9), DateTime(2026, 12, day, 20)),
        ],
      ]),
      eating: EatingLog.of([
        for (final day in [10, 11, 14, 15, 16])
          Meal(
            time: DateTime(2026, 12, day, 12),
            carbs: 60,
            glucoseMgdl: 120,
            bolus: 3,
            entries: const [],
          ),
      ]),
      lead: lead,
      window: const Duration(days: 84),
      now: friday,
    );

    test('weekday and weekend apart, with the days they rest on', () {
      final lunch = overview.weekday.single;

      expect(lunch.minuteOfDay, 12 * 60);
      expect((lunch.eatenDays, lunch.askedDays), (4, 5));
      expect(overview.weekend, isEmpty);
    });

    test('home is where the nights are, not the longest days', () {
      expect(overview.home!.isNear(home), isTrue);
    });

    test('covers only what both histories know', () {
      expect(overview.since, DateTime(2026, 12, 10, 12));
    });
  });

  Future<void> show(WidgetTester tester, RoutineOverview overview) async {
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(child: RoutineOverviewSection(overview)),
        ),
      ),
    );
    await settleLocalized(tester);
  }

  testWidgets('names home and measures other places from it', (tester) async {
    await show(
      tester,
      const RoutineOverview(
        lead: lead,
        home: home,
        weekday: [
          MealRoutine(
            minuteOfDay: 12 * 60,
            carbs: 60,
            place: office,
            eatenDays: 4,
            askedDays: 5,
          ),
        ],
        weekend: [
          MealRoutine(
            minuteOfDay: 10 * 60 + 5,
            carbs: 45,
            place: home,
            afterWakeMinutes: 30,
            wakeSpan: (from: 8 * 60, to: 10 * 60),
          ),
        ],
      ),
    );

    await tester.tap(find.text('Weekdays'));
    await tester.pumpAndSettle();

    expect(find.byType(RoutineRow), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);
    expect(find.text('3.1 km from home'), findsOneWidget);
    expect(find.text('60 g carbs, offer 11:40'), findsOneWidget);
    expect(find.text('4 of 5'), findsOneWidget);

    await tester.tap(find.text('Weekend'));
    await tester.pumpAndSettle();

    expect(find.text('10:05'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('45 g carbs, ~30 min after getting up'), findsOneWidget);
  });

  testWidgets('says why nothing is shown', (tester) async {
    await show(tester, const RoutineOverview.off());
    expect(find.text('Pattern recognition is off'), findsOneWidget);

    const nothing = RoutineOverview(lead: lead, weekday: [], weekend: []);
    await show(tester, nothing);
    await tester.tap(find.text('Weekend'));
    await tester.pumpAndSettle();
    expect(find.text('No weekend pattern yet'), findsOneWidget);

    await show(
      tester,
      const RoutineOverview(
        lead: lead,
        weekday: [],
        weekend: [],
        hasLocation: false,
      ),
    );
    expect(find.text('No location known'), findsOneWidget);
  });
}

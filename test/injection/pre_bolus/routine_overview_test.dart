import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/pre_bolus/eating_log.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/place/place_history.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview_section.dart';
import 'package:insulink/src/injection/pre_bolus/routine_row.dart';
import 'package:insulink/src/injection/pre_bolus/switched_off_routines.dart';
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

    test('one list, with the weekdays and the days they rest on', () {
      final lunch = overview.routines.single;

      expect(lunch.minuteOfDay, 12 * 60);
      expect((lunch.eatenDays, lunch.askedDays), (4, 5));
      expect(lunch.weekdays, {1, 2, 3, 4, 5});
    });

    test('home is where the nights are, not the longest days', () {
      expect(overview.home!.isNear(home), isTrue);
    });

    test('covers only what both histories know', () {
      expect(overview.since, DateTime(2026, 12, 10, 12));
    });
  });

  /// Dinner at home every evening, on days at the office and days off alike.
  test('a meal on both kinds of day is one row, every day', () {
    final days = [for (var day = 1; day <= 17; day++) DateTime(2026, 12, day)];
    final overview = RoutineOverview.from(
      places: PlaceHistory([
        for (final day in days)
          if (day.weekday < DateTime.saturday) ...[
            stay(home, day, day.add(const Duration(hours: 8))),
            stay(
              office,
              day.add(const Duration(hours: 9)),
              day.add(const Duration(hours: 18)),
            ),
            stay(
              home,
              day.add(const Duration(hours: 19)),
              day.add(const Duration(hours: 23)),
            ),
          ] else
            stay(home, day, day.add(const Duration(hours: 23))),
      ]),
      eating: EatingLog.of([
        for (final day in days)
          Meal(
            time: day.add(const Duration(hours: 20)),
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

    expect(overview.routines.single.weekdays, MealRoutine.everyDay);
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
        routines: [
          MealRoutine(
            minuteOfDay: 12 * 60,
            carbs: 60,
            place: office,
            eatenDays: 4,
            askedDays: 5,
            weekdays: {2, 3, 4, 5, 6},
          ),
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

    expect(find.byType(RoutineRow), findsNWidgets(2));
    expect(find.text('12:00'), findsOneWidget);
    expect(find.text('3.1 km from home'), findsOneWidget);
    expect(find.text('60 g carbs, offer 11:40'), findsOneWidget);
    expect(find.text('Tue Wed Thu Fri Sat'), findsOneWidget);
    expect(find.text('4 of 5'), findsOneWidget);
    expect(find.text('Every day'), findsOneWidget);
    expect(find.text('10:05'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('45 g carbs, ~30 min after getting up'), findsOneWidget);
  });

  testWidgets('a switched-off routine is dimmed and opens its switch', (
    tester,
  ) async {
    const lunch = MealRoutine(
      minuteOfDay: 12 * 60,
      carbs: 60,
      place: office,
      eatenDays: 4,
      askedDays: 5,
    );
    await show(
      tester,
      RoutineOverview(
        lead: lead,
        home: home,
        routines: const [lunch],
        switchedOff: const SwitchedOffRoutines.none().switched(
          lunch,
          off: true,
        ),
      ),
    );

    expect(find.text('Off'), findsOneWidget);
    expect(find.text('4 of 5'), findsNothing);

    await tester.tap(find.byType(RoutineRow));
    await tester.pumpAndSettle();

    expect(find.text('Offer a pre-bolus'), findsOneWidget);
    expect(find.text('Name the place'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('says why nothing is shown', (tester) async {
    await show(tester, const RoutineOverview.off());
    expect(find.text('Pattern recognition is off'), findsOneWidget);

    const nothing = RoutineOverview(lead: lead, routines: []);
    await show(tester, nothing);
    expect(find.text('No pattern yet'), findsOneWidget);

    await show(
      tester,
      const RoutineOverview(lead: lead, routines: [], hasLocation: false),
    );
    expect(find.text('No location known'), findsOneWidget);
  });
}

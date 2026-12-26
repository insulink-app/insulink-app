import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/google_health/heart_rate_period.dart';
import 'package:insulink/src/google_health/heart_rate_range_chart.dart';
import 'package:insulink/src/google_health/heart_rate_zones.dart';
import 'package:insulink/src/google_health/pulse_day_summary.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// A week of pulse draws one bar per day that has samples, split at the
/// elevated threshold, and a tap on a bar opens its day.
void main() {
  final week = HeartRatePeriod.week(DateTime(2026, 12, 23));
  final summaries = PulseDaySummaries.of([
    (at: DateTime(2026, 12, 21, 8), bpm: 55),
    (at: DateTime(2026, 12, 21, 18), bpm: 130),
    (at: DateTime(2026, 12, 23, 9), bpm: 60),
    (at: DateTime(2026, 12, 23, 10), bpm: 90),
  ]);

  Future<List<DateTime>> pumpChart(WidgetTester tester) async {
    installSecureStorageMock();
    await Locales.init(['en']);
    final opened = <DateTime>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            height: 240,
            child: HeartRateRangeChart(
              period: week,
              summaries: summaries,
              zones: const HeartRateZones(),
              firstDay: 0,
              visibleDays: 7,
              onOpenDay: opened.add,
            ),
          ),
        ),
      ),
    );
    await settleLocalized(tester);
    return opened;
  }

  testWidgets('one bar per day with samples, a gap for the others', (
    tester,
  ) async {
    await pumpChart(tester);
    final groups = tester
        .widget<BarChart>(find.byType(BarChart))
        .data
        .barGroups;
    expect(groups, hasLength(7));
    expect(groups.map((group) => group.barRods.length), [1, 0, 1, 0, 0, 0, 0]);
    final monday = groups.first.barRods.single;
    expect((monday.fromY, monday.toY), (55, 130));
    expect(monday.rodStackItems.map((item) => (item.fromY, item.toY)), [
      (55, 100),
      (100, 130),
    ]);
    expect(groups[2].barRods.single.rodStackItems, hasLength(1));
    expect(find.text('Mon'), findsOneWidget);
  });

  testWidgets('a tap on a bar opens its day', (tester) async {
    final opened = await pumpChart(tester);
    final chart = tester.getRect(find.byType(BarChart));
    final plotWidth = chart.width - HeartRateRangeChart.axisInset;
    final mondayX = chart.left + HeartRateRangeChart.axisInset + plotWidth / 14;
    await tester.tapAt(Offset(mondayX, chart.center.dy - 20));
    await tester.pump();
    expect(opened, [DateTime(2026, 12, 21)]);
  });
}

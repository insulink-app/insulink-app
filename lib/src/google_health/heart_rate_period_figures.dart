import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/key_value_row.dart';
import 'package:insulink/src/base/metric_grid.dart';
import 'package:insulink/src/base/stat_strip.dart';
import 'package:insulink/src/google_health/google_health_state.dart';
import 'package:insulink/src/google_health/heart_rate_period.dart';
import 'package:insulink/src/google_health/pulse_day_summary.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/sport/sport_format.dart';
import 'package:provider/provider.dart';

/// The figures of a week or month of pulse: Ø / Min / Max over every sample of
/// the [period], and under them the mean resting heart rate of its days when
/// the health archive has any.
class HeartRatePeriodFigures extends StatelessWidget {
  const HeartRatePeriodFigures({
    super.key,
    required this.period,
    required this.summaries,
  });

  final HeartRatePeriod period;
  final PulseDaySummaries summaries;

  @override
  Widget build(BuildContext context) {
    final resting = _restingAverage(context);
    final averageKey = period.monthly
        ? 'google_health.hr_avg_month'
        : 'google_health.hr_avg_week';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatStrip(
          cells: [
            _bpmCell(context, averageKey, summaries.average.round()),
            _bpmCell(context, 'google_health.hr_min', summaries.min),
            _bpmCell(context, 'google_health.hr_max', summaries.max),
          ],
        ),
        if (resting != null) ...[
          const SizedBox(height: 10),
          InkPanel.list(
            rows: [
              KeyValueRow(
                label: Locales.string(
                  context,
                  'google_health.resting_hr_average',
                ),
                value: '${sportInt(resting)} bpm',
              ),
            ],
          ),
        ],
      ],
    );
  }

  MetricCell _bpmCell(BuildContext context, String labelKey, int value) => (
    label: Locales.string(context, labelKey),
    value: sportInt(value),
    unit: 'bpm',
  );

  /// The mean of the resting heart rates the archive holds for the period's
  /// days, null when it holds none.
  int? _restingAverage(BuildContext context) {
    final rates = [
      for (final day in context.watch<GoogleHealthState>().archive)
        if (day.restingHr != null && period.contains(day.date)) day.restingHr!,
    ];
    if (rates.isEmpty) {
      return null;
    }
    return (rates.reduce((sum, rate) => sum + rate) / rates.length).round();
  }
}

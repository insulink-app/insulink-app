import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:insulink/src/base/touched_bar.dart';
import 'package:insulink/src/google_health/heart_rate_period.dart';
import 'package:insulink/src/google_health/heart_rate_range_tooltip.dart';
import 'package:insulink/src/google_health/heart_rate_zones.dart';
import 'package:insulink/src/google_health/pulse_day_summary.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// A week or month of pulse as one floating bar per day, from the day's
/// lowest to its highest bpm: accent below the "elevated" threshold, violet
/// from there on, the threshold dashed as on the day's curve. A day without
/// samples leaves a gap.
///
/// Shows the [visibleDays] days from [firstDay] on (indexes into [period]), so
/// the view around it can zoom into a month. Holding or scrubbing a bar reads
/// it out, with the other bars faded so it is plain which one ([TouchedBar]);
/// a tap opens that day through [onOpenDay].
class HeartRateRangeChart extends StatefulWidget {
  const HeartRateRangeChart({
    super.key,
    required this.period,
    required this.summaries,
    required this.zones,
    required this.firstDay,
    required this.visibleDays,
    required this.onOpenDay,
  });

  final HeartRatePeriod period;
  final PulseDaySummaries summaries;
  final HeartRateZones zones;
  final int firstDay;
  final int visibleDays;
  final ValueChanged<DateTime> onOpenDay;

  /// Width of the axis labels left of the plot.
  static const double axisInset = 36;

  @override
  State<HeartRateRangeChart> createState() => _HeartRateRangeChartState();
}

class _HeartRateRangeChartState extends State<HeartRateRangeChart> {
  /// A day whose samples all read the same still gets a bar this tall.
  static const _minBarBpm = 2;

  /// Index into the period of the day under the finger.
  int? _touchedDay;

  HeartRatePeriod get period => widget.period;
  PulseDaySummaries get summaries => widget.summaries;
  HeartRateZones get zones => widget.zones;
  int get firstDay => widget.firstDay;
  int get visibleDays => widget.visibleDays;

  TouchedBar get _touched => TouchedBar(
    position: _touchedDay == null ? null : _touchedDay! - firstDay,
    count: visibleDays,
  );

  /// Thinner the more days share the width.
  double get _rodWidth => (190 / visibleDays).clamp(5.0, 16.0);

  void _touch(int? day) {
    if (day != _touchedDay) {
      setState(() => _touchedDay = day);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BarChart(_data(context, context.ink), duration: Duration.zero);
  }

  /// The y range spans at least 40 bpm, like the day's curve, and both ends
  /// sit on a grid line, so the axis labels are evenly spaced.
  BarChartData _data(BuildContext context, InsulinkColors colors) {
    final spread = math.max(summaries.max - summaries.min, 40);
    final yInterval = (spread / 4 / 10).ceil() * 10.0;
    final yMin = (summaries.min / yInterval).floor() * yInterval;
    final rawMax = (summaries.max / yInterval).ceil() * yInterval;
    final yMax = math.max(rawMax, yMin + 40);
    return BarChartData(
      minY: yMin,
      maxY: yMax,
      alignment: BarChartAlignment.spaceAround,
      gridData: FlGridData(
        drawVerticalLine: false,
        horizontalInterval: yInterval,
        getDrawingHorizontalLine: (_) =>
            FlLine(color: colors.line, strokeWidth: 1),
      ),
      borderData: FlBorderData(show: false),
      extraLinesData: ExtraLinesData(
        horizontalLines: [
          HorizontalLine(
            y: zones.elevated.toDouble(),
            color: colors.pulseHigh.withValues(alpha: 0.7),
            strokeWidth: 1,
            dashArray: const [3, 4],
          ),
        ],
      ),
      titlesData: _titles(context, colors, yInterval),
      barTouchData: HeartRateRangeTooltip(
        period: period,
        summaries: summaries,
        onOpenDay: widget.onOpenDay,
        touched: _touched,
        rodWidth: _rodWidth,
        onTouchedDay: _touch,
      ).touch(context),
      barGroups: [
        for (var day = firstDay; day < firstDay + visibleDays; day++)
          _group(day, colors),
      ],
    );
  }

  BarChartGroupData _group(int day, InsulinkColors colors) {
    final summary = summaries.on(period.dayAt(day));
    return BarChartGroupData(
      x: day,
      barRods: [if (summary != null) _rod(summary, colors, day - firstDay)],
    );
  }

  /// The bar of one day at [position] from the left, split at the elevated
  /// threshold.
  BarChartRodData _rod(
    PulseDaySummary summary,
    InsulinkColors colors,
    int position,
  ) {
    final low = summary.min.toDouble();
    final high = math.max(summary.max, summary.min + _minBarBpm).toDouble();
    final split = zones.elevated.toDouble().clamp(low, high);
    final calm = _touched.tint(colors.accent, position);
    final elevated = _touched.tint(colors.pulseHigh, position);
    return BarChartRodData(
      fromY: low,
      toY: high,
      width: _rodWidth,
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(_rodWidth / 2),
      rodStackItems: [
        if (split > low) BarChartRodStackItem(low, split, calm),
        if (high > split) BarChartRodStackItem(split, high, elevated),
      ],
    );
  }

  FlTitlesData _titles(
    BuildContext context,
    InsulinkColors colors,
    double yInterval,
  ) {
    final style = InkText.axis.copyWith(fontSize: 12, color: colors.muted);
    return FlTitlesData(
      topTitles: const AxisTitles(),
      rightTitles: const AxisTitles(),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          interval: yInterval,
          reservedSize: HeartRateRangeChart.axisInset,
          maxIncluded: false,
          getTitlesWidget: (value, meta) => SideTitleWidget(
            meta: meta,
            child: Text('${value.round()}', style: style),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 22,
          getTitlesWidget: (value, meta) => SideTitleWidget(
            meta: meta,
            child: Text(_dayLabel(context, value.toInt()), style: style),
          ),
        ),
      ),
    );
  }

  /// The weekday under each bar of a week; in a month the day of the month,
  /// under every bar once few are left, otherwise under every seventh.
  String _dayLabel(BuildContext context, int day) {
    final date = period.dayAt(day);
    if (!period.monthly) {
      return Locales.string(context, 'date.weekday.${date.weekday}');
    }
    return visibleDays <= 10 || day % 7 == 0 ? '${date.day}' : '';
  }
}

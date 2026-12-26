import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:insulink/src/base/touched_bar.dart';
import 'package:insulink/src/google_health/heart_rate_period.dart';
import 'package:insulink/src/google_health/pulse_day_summary.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:intl/intl.dart';

/// Touch on the range bars of a [period]: holding or scrubbing a bar reads
/// out the day's span, its mean and its date, and a tap opens the day through
/// [onOpenDay]. The tooltip stays inside the chart box, the panel around the
/// chart clips whatever is drawn outside of it, and opens beside the bar
/// [touched] names, which [onTouchedDay] keeps up to date.
class HeartRateRangeTooltip {
  const HeartRateRangeTooltip({
    required this.period,
    required this.summaries,
    required this.onOpenDay,
    required this.touched,
    required this.rodWidth,
    required this.onTouchedDay,
  });

  final HeartRatePeriod period;
  final PulseDaySummaries summaries;
  final ValueChanged<DateTime> onOpenDay;
  final TouchedBar touched;
  final double rodWidth;

  /// Hears the day index under the finger, null once it lifts.
  final ValueChanged<int?> onTouchedDay;

  BarTouchData touch(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BarTouchData(
      touchExtraThreshold: const EdgeInsets.symmetric(
        horizontal: 6,
        vertical: 24,
      ),
      touchCallback: _onTouch,
      touchTooltipData: BarTouchTooltipData(
        getTooltipColor: (_) => scheme.inverseSurface,
        tooltipBorderRadius: BorderRadius.circular(8),
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        tooltipHorizontalAlignment: touched.tooltipSide,
        tooltipHorizontalOffset: touched.tooltipOffset(rodWidth),
        getTooltipItem: (group, _, _, _) => _item(context, scheme, group.x),
      ),
    );
  }

  void _onTouch(FlTouchEvent event, BarTouchResponse? response) {
    final spot = response?.spot;
    onTouchedDay(
      event.isInterestedForInteractions ? spot?.touchedBarGroup.x : null,
    );
    if (event is FlTapUpEvent && spot != null) {
      onOpenDay(period.dayAt(spot.touchedBarGroup.x));
    }
  }

  BarTooltipItem? _item(BuildContext context, ColorScheme scheme, int day) {
    final date = period.dayAt(day);
    final summary = summaries.on(date);
    if (summary == null) {
      return null;
    }
    final locale = Localizations.localeOf(context).toLanguageTag();
    final average = Locales.string(
      context,
      'google_health.hr_day_average',
      params: ['${summary.average.round()}'],
    );
    return BarTooltipItem(
      Locales.string(
        context,
        'google_health.hr_span',
        params: ['${summary.min}', '${summary.max}'],
      ),
      TextStyle(
        color: scheme.onInverseSurface,
        fontWeight: FontWeight.bold,
        fontSize: 13,
      ),
      children: [
        TextSpan(
          text: '\n$average\n${DateFormat.MMMEd(locale).format(date)}',
          style: TextStyle(
            color: scheme.onInverseSurface.withValues(alpha: 0.7),
            fontWeight: FontWeight.normal,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

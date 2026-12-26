import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:insulink/src/base/pinch_zoom_listener.dart';
import 'package:insulink/src/google_health/heart_rate_chart_card.dart';
import 'package:insulink/src/google_health/heart_rate_period.dart';
import 'package:insulink/src/google_health/heart_rate_period_figures.dart';
import 'package:insulink/src/google_health/heart_rate_period_pager.dart';
import 'package:insulink/src/google_health/heart_rate_period_source.dart';
import 'package:insulink/src/google_health/heart_rate_range_chart.dart';
import 'package:insulink/src/google_health/heart_rate_zones.dart';
import 'package:insulink/src/google_health/pulse_day_summary.dart';
import 'package:insulink/src/localization/locale_text.dart';

/// The pulse of a week or a month, summed up per day: a pager through the
/// periods, the period's figures and one min to max bar per day. Two fingers
/// zoom into a month down to a week of bars and pan across it, like the day's
/// curve; a tap on a bar opens that day ([onOpenDay]).
class HeartRatePeriodView extends StatefulWidget {
  const HeartRatePeriodView({
    super.key,
    required this.interval,
    required this.zones,
    required this.onOpenDay,
  });

  final HeartRateInterval interval;
  final HeartRateZones zones;
  final ValueChanged<DateTime> onOpenDay;

  @override
  State<HeartRatePeriodView> createState() => _HeartRatePeriodViewState();
}

class _HeartRatePeriodViewState extends State<HeartRatePeriodView> {
  static const _source = HeartRatePeriodSource();

  /// The fewest bars a pinch leaves on screen.
  static const double _minSpanDays = 7;

  late HeartRatePeriod _period = HeartRatePeriod.of(
    widget.interval,
    DateTime.now(),
  );

  /// The period's days once read; null shows the loader.
  PulseDaySummaries? _summaries;

  /// How many days the chart shows, ending [_panDays] before the period's
  /// last day. Fractional while the fingers move, rounded for the bars.
  late double _spanDays;
  double _panDays = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Shows what the last read of the period found straight away and reads it
  /// again behind that, zoomed all the way out.
  void _load() {
    final period = _period;
    _spanDays = period.dayCount.toDouble();
    _panDays = 0;
    _summaries = _source.remembered(period);
    _source.summaries(period).then((fresh) {
      if (mounted && _period == period) {
        setState(() => _summaries = fresh);
      }
    });
  }

  void _show(HeartRatePeriod period) {
    setState(() {
      _period = period;
      _load();
    });
  }

  /// Zooms around the fingers and pans by their sideways travel; fingers
  /// moving right bring earlier days in. A week is already at its closest.
  void _pinch(PinchStep step) {
    if (step.scale <= 0) {
      return;
    }
    final allDays = _period.dayCount.toDouble();
    final closest = math.min(_minSpanDays, allDays);
    final span = (_spanDays / step.scale).clamp(closest, allDays);
    var delta = (_spanDays - span) * (1 - step.focalFraction);
    if (step.plotWidth > 0) {
      delta += step.focalTravelX * span / step.plotWidth;
    }
    setState(() {
      _spanDays = span;
      _panDays = (_panDays + delta).clamp(0, allDays - span);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
          child: HeartRatePeriodPager(period: _period, onShow: _show),
        ),
        Expanded(child: _body(context)),
      ],
    );
  }

  Widget _body(BuildContext context) {
    final summaries = _summaries;
    if (summaries == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (summaries.isEmpty) {
      return Center(child: LocaleText('google_health.detail.empty'));
    }
    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 96),
      children: [
        HeartRatePeriodFigures(period: _period, summaries: summaries),
        const SizedBox(height: 18),
        HeartRateChartCard(zones: widget.zones, chart: _chart(summaries)),
      ],
    );
  }

  Widget _chart(PulseDaySummaries summaries) {
    final visibleDays = _spanDays.round();
    final hiddenLater = _panDays.round();
    return PinchZoomListener(
      axisInset: HeartRateRangeChart.axisInset,
      onPinch: _pinch,
      child: HeartRateRangeChart(
        period: _period,
        summaries: summaries,
        zones: widget.zones,
        firstDay: math.max(0, _period.dayCount - hiddenLater - visibleDays),
        visibleDays: visibleDays,
        onOpenDay: widget.onOpenDay,
      ),
    );
  }
}

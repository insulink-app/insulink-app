import 'package:flutter/material.dart';
import 'package:insulink/src/base/metric_grid.dart';
import 'package:insulink/src/base/pinch_zoom_listener.dart';
import 'package:insulink/src/base/segmented_toggle.dart';
import 'package:insulink/src/base/stat_strip.dart';
import 'package:insulink/src/google_health/google_health_state.dart';
import 'package:insulink/src/google_health/heart_rate_chart.dart';
import 'package:insulink/src/google_health/heart_rate_chart_card.dart';
import 'package:insulink/src/google_health/heart_rate_zones.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/sport/sport_format.dart';
import 'package:provider/provider.dart';

/// One day's pulse under the day pager: Ø / Min / Max over the visible
/// window, the 24 / 12 / 6 h selector and the curve. The window is
/// [rangeHours] wide and ends [panHours] before [end]; the view above owns
/// both and hears the selector ([onRange]) and the two-finger zoom ([onPinch]).
class HeartRateDayContent extends StatelessWidget {
  const HeartRateDayContent({
    super.key,
    required this.samples,
    required this.end,
    required this.isToday,
    required this.zones,
    required this.rangeHours,
    required this.panHours,
    required this.onRange,
    required this.onPinch,
  });

  /// The day's curve as loaded, without the band's live samples.
  final List<HrSample> samples;

  /// Right edge of the loaded day: the load time for today, else the day's end.
  final DateTime end;
  final bool isToday;
  final HeartRateZones zones;
  final double rangeHours;
  final double panHours;
  final ValueChanged<int> onRange;
  final ValueChanged<PinchStep> onPinch;

  /// Whole clock hour at/just before [end] — the X=0 reference, so integer X
  /// values land on whole clock hours (the tick labels).
  DateTime get _wholeHour => DateTime(end.year, end.month, end.day, end.hour);

  /// Chart X of a time: hours relative to [_wholeHour] (negative = earlier).
  double _xOf(DateTime at) => at.difference(_wholeHour).inSeconds / 3600;

  /// For today the right edge rolls to now so live samples streaming past the
  /// load-time [end] stay on the chart; past days pin to [end]. A pan moves
  /// it back.
  double get _rightX => _xOf(isToday ? DateTime.now() : end) - panHours;
  double get _leftX => _rightX - rangeHours;

  @override
  Widget build(BuildContext context) {
    final monitor = context.read<GoogleHealthState>().liveHrMonitor;
    return ListenableBuilder(
      listenable: monitor,
      builder: (context, _) => _body(context, _mergeLive(context)),
    );
  }

  /// Live BLE samples the worn band is streaming now, newer than the freshest
  /// Health Connect sample — Health Connect lags the band by hours, so this
  /// bridges the gap to the live pulse. Only for today.
  List<HrSample> _mergeLive(BuildContext context) {
    if (!isToday) {
      return samples;
    }
    final live = context.read<GoogleHealthState>().liveHrMonitor.liveHistory;
    final cutoff = samples.isEmpty ? null : samples.last.at;
    final extra = [
      for (final sample in live)
        if (cutoff == null || sample.at.isAfter(cutoff)) sample,
    ];
    return extra.isEmpty ? samples : [...samples, ...extra];
  }

  Widget _body(BuildContext context, List<HrSample> merged) {
    final visible = [
      for (final sample in merged)
        if (_xOf(sample.at) >= _leftX && _xOf(sample.at) <= _rightX) sample,
    ];
    if (visible.isEmpty) {
      return Center(child: LocaleText('google_health.detail.empty'));
    }
    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 96),
      children: [
        _figures(context, visible),
        const SizedBox(height: 18),
        SegmentedToggle<int>.page(
          expand: true,
          selected: rangeHours == rangeHours.roundToDouble()
              ? rangeHours.round()
              : -1,
          onChanged: onRange,
          options: const [
            (value: 24, label: '24 h'),
            (value: 12, label: '12 h'),
            (value: 6, label: '6 h'),
          ],
        ),
        const SizedBox(height: 10),
        HeartRateChartCard(zones: zones, chart: _chart(visible)),
      ],
    );
  }

  Widget _figures(BuildContext context, List<HrSample> visible) {
    final bpms = visible.map((sample) => sample.bpm);
    final average = bpms.reduce((sum, bpm) => sum + bpm) / visible.length;
    final lowest = bpms.reduce((low, bpm) => low < bpm ? low : bpm);
    final highest = bpms.reduce((high, bpm) => high > bpm ? high : bpm);
    return StatStrip(
      cells: [
        _bpmCell(context, 'google_health.hr_avg', average.round()),
        _bpmCell(context, 'google_health.hr_min', lowest),
        _bpmCell(context, 'google_health.hr_max', highest),
      ],
    );
  }

  MetricCell _bpmCell(BuildContext context, String labelKey, int value) => (
    label: Locales.string(context, labelKey),
    value: sportInt(value),
    unit: 'bpm',
  );

  Widget _chart(List<HrSample> visible) {
    return PinchZoomListener(
      axisInset: 36,
      onPinch: onPinch,
      child: HeartRateChart(
        samples: visible,
        zones: zones,
        wholeHour: _wholeHour,
        leftX: _leftX,
        rightX: _rightX,
      ),
    );
  }
}

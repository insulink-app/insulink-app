import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:insulink/src/base/day_pager.dart';
import 'package:insulink/src/base/pinch_zoom_listener.dart';
import 'package:insulink/src/google_health/heart_rate_chart.dart';
import 'package:insulink/src/google_health/heart_rate_day_content.dart';
import 'package:insulink/src/google_health/heart_rate_day_source.dart';
import 'package:insulink/src/google_health/heart_rate_zones.dart';
import 'package:insulink/src/google_health/intraday_pulse_store.dart';
import 'package:insulink/src/localization/locale_text.dart';

/// Intraday heart-rate curve for a single day (pulse over the day) with a day
/// picker, a 24 / 12 / 6 h window selector (like the glucose chart) and a
/// Ø / Min / Max header computed over the visible window. Samples come from
/// [HeartRateDaySource]: the local store, Health Connect or the account, so
/// the pager reaches every past day. Opens on [initialDay], today when null.
class HeartRateDayView extends StatefulWidget {
  const HeartRateDayView({super.key, required this.zones, this.initialDay});

  final HeartRateZones zones;
  final DateTime? initialDay;

  @override
  State<HeartRateDayView> createState() => _HeartRateDayViewState();
}

class _HeartRateDayViewState extends State<HeartRateDayView> {
  static const _kRangeKey = 'hr_range_hours';
  static const _storage = FlutterSecureStorage();
  static const _pulseStore = IntradayPulseStore();

  /// In-process per-day cache of the last curve read from the store, so
  /// reopening the page (or switching days back) shows it instantly instead of a
  /// loader while the store/Health-Connect refresh runs. Persistence lives in
  /// [_pulseStore]; this is only a synchronous shortcut.
  static final Map<DateTime, List<HrSample>> _memory = {};

  late DateTime _day = widget.initialDay ?? _today();

  /// Right edge of the window (captured when the data is loaded so the X axis and
  /// the query share one anchor): now for today, else the selected day's end.
  late DateTime _end;

  /// The day's curve once anything is known, newest source last; null shows
  /// the loader. Kept across a refresh so the page never blanks to load.
  List<HrSample>? _samples;

  /// Visible window in hours, ending [_panHours] before [_end]. The toggle
  /// jumps to 24 / 12 / 6; two fingers zoom it between [_minRangeHours] and
  /// 24 and pan it across the loaded day, like the glucose chart.
  double _rangeHours = 24;
  double _panHours = 0;
  static const double _minRangeHours = 0.5;

  @override
  void initState() {
    super.initState();
    _load();
    _loadRange();
  }

  DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool get _isToday => _day == _today();

  /// Shows the day straight away: the in-process [_memory] curve if there is
  /// one, else what the local pulse store already holds. Health Connect is read
  /// behind it and swapped in when it answers, so the page never waits on it.
  void _load() {
    _end = _isToday ? DateTime.now() : _day.add(const Duration(days: 1));
    final day = _day;
    _samples = _memory[day];
    if (_samples == null) {
      _pulseStore.rangeCurve(_from, _end).then((stored) {
        if (stored.isNotEmpty && _samples == null) {
          _show(day, stored);
        }
      });
    }
    _refresh(day).then((fresh) => _show(day, fresh));
  }

  DateTime get _from => _end.subtract(const Duration(hours: 24));

  void _show(DateTime day, List<HrSample> samples) {
    if (mounted && _day == day) {
      setState(() => _samples = samples);
    }
  }

  /// The window's curve from [HeartRateDaySource], cached for the day.
  Future<List<HrSample>> _refresh(DateTime day) async {
    final curve = await const HeartRateDaySource().curve(_from, _end);
    _memory[day] = curve;
    return curve;
  }

  Future<void> _loadRange() async {
    final stored = int.tryParse(await _storage.read(key: _kRangeKey) ?? '');
    if (mounted && (stored == 6 || stored == 12 || stored == 24)) {
      setState(() => _rangeHours = stored!.toDouble());
    }
  }

  void _setRange(int hours) {
    setState(() {
      _rangeHours = hours.toDouble();
      _panHours = _panHours.clamp(0, 24 - _rangeHours);
    });
    _storage.write(key: _kRangeKey, value: '$hours');
  }

  /// Zooms around the fingers (the time under them stays put) and pans by
  /// their sideways travel; fingers moving right bring earlier pulse in.
  void _pinch(PinchStep step) {
    if (step.scale <= 0) {
      return;
    }
    final oldRange = _rangeHours;
    final newRange = (oldRange / step.scale).clamp(_minRangeHours, 24.0);
    var delta = (oldRange - newRange) * (1 - step.focalFraction);
    if (step.plotWidth > 0) {
      delta += step.focalTravelX * newRange / step.plotWidth;
    }
    setState(() {
      _rangeHours = newRange;
      _panHours = (_panHours + delta).clamp(0, 24 - newRange);
    });
  }

  void _shift(int days) {
    final next = _day.add(Duration(days: days));
    if (next.isAfter(_today())) {
      return;
    }
    setState(() {
      _day = next;
      _panHours = 0;
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
          child: DayPager(
            date: _day,
            onPrevious: () => _shift(-1),
            onNext: _isToday ? null : () => _shift(1),
          ),
        ),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _body() {
    final samples = _samples;
    if (samples == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (samples.isEmpty && !_isToday) {
      return Center(child: LocaleText('google_health.detail.empty'));
    }
    return HeartRateDayContent(
      samples: samples,
      end: _end,
      isToday: _isToday,
      zones: widget.zones,
      rangeHours: _rangeHours,
      panHours: _panHours,
      onRange: _setRange,
      onPinch: _pinch,
    );
  }
}

import 'package:flutter/material.dart';
import 'package:insulink/src/base/segmented_toggle.dart';
import 'package:insulink/src/google_health/heart_rate_day_view.dart';
import 'package:insulink/src/google_health/heart_rate_hero.dart';
import 'package:insulink/src/google_health/heart_rate_period.dart';
import 'package:insulink/src/google_health/heart_rate_period_view.dart';
import 'package:insulink/src/google_health/heart_rate_zones.dart';
import 'package:insulink/src/google_health/heart_rate_zones_sheet.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// The heart-rate page: the live pulse on top, then the pulse of a day, a
/// week or a month. A day is the minute curve ([HeartRateDayView]); a week
/// and a month are summed up to one min to max bar per day
/// ([HeartRatePeriodView]), and a tap on a bar opens that day
/// (docs/HEART_RATE_PAGE.md).
class HeartRatePage extends StatefulWidget {
  const HeartRatePage({super.key});

  @override
  State<HeartRatePage> createState() => _HeartRatePageState();
}

class _HeartRatePageState extends State<HeartRatePage> {
  HeartRateInterval _interval = HeartRateInterval.day;

  /// The day a tapped bar opened; null opens the day view on today.
  DateTime? _openedDay;

  /// User-configurable pulse zones (green / orange / red).
  HeartRateZones _zones = const HeartRateZones();

  @override
  void initState() {
    super.initState();
    HeartRateZones.load().then((zones) {
      if (mounted) {
        setState(() => _zones = zones);
      }
    });
  }

  Future<void> _editZones() async {
    final updated = await showHeartRateZonesSheet(context, _zones);
    if (updated != null && mounted) {
      setState(() => _zones = updated);
    }
  }

  /// The toggle starts each interval at now.
  void _setInterval(HeartRateInterval interval) {
    setState(() {
      _interval = interval;
      _openedDay = null;
    });
  }

  void _openDay(DateTime day) {
    setState(() {
      _interval = HeartRateInterval.day;
      _openedDay = day;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        title: LocaleText('google_health.heart_rate'),
        actions: [
          IconButton(
            icon: const Icon(PhosphorIconsBold.slidersHorizontal),
            tooltip: Locales.string(context, 'google_health.hr_zones.title'),
            onPressed: _editZones,
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: HeartRateHero(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: _intervalToggle(context),
          ),
          Expanded(child: _view()),
        ],
      ),
    );
  }

  Widget _intervalToggle(BuildContext context) {
    return SegmentedToggle<HeartRateInterval>.page(
      expand: true,
      semanticsLabel: Locales.string(context, 'google_health.hr_interval._'),
      selected: _interval,
      onChanged: _setInterval,
      options: [
        for (final interval in HeartRateInterval.values)
          (
            value: interval,
            label: Locales.string(
              context,
              'google_health.hr_interval.${interval.name}',
            ),
          ),
      ],
    );
  }

  Widget _view() {
    if (_interval == HeartRateInterval.day) {
      return HeartRateDayView(zones: _zones, initialDay: _openedDay);
    }
    return HeartRatePeriodView(
      key: ValueKey(_interval),
      interval: _interval,
      zones: _zones,
      onOpenDay: _openDay,
    );
  }
}

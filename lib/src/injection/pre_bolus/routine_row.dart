import 'package:flutter/material.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/place_distance_text.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// One routine: when, where, how much, on which weekdays, and how many days it
/// rests on. The time
/// keeps to its column and shrinks rather than wraps under a large system font.
class RoutineRow extends StatelessWidget {
  const RoutineRow(
    this.routine, {
    super.key,
    required this.lead,
    this.name,
    this.home,
    this.onTap,
  });

  final MealRoutine routine;
  final Duration lead;
  final String? name;
  final GeoPlace? home;

  /// Opens the place, to name it or to change its border.
  final VoidCallback? onTap;

  static const double _timeWidth = 84;

  @override
  Widget build(BuildContext context) {
    final muted = context.ink.muted;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: InkSpace.panelPadding,
          vertical: 14,
        ),
        child: Row(
          children: [
            SizedBox(
              width: _timeWidth,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    _clock(routine.minuteOfDay),
                    style: InkText.deviceTitle,
                  ),
                ),
              ),
            ),
            Expanded(child: _placeAndSize(context, muted)),
            const SizedBox(width: 12),
            _evidence(context, muted),
          ],
        ),
      ),
    );
  }

  Widget _placeAndSize(BuildContext context, Color muted) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(_place(context), style: InkText.rowTitle),
        Text(_detail(context), style: InkText.label.copyWith(color: muted)),
        Text(_weekdays(context), style: InkText.caption.copyWith(color: muted)),
      ],
    );
  }

  Widget _evidence(BuildContext context, Color muted) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 2,
      children: [
        Text(
          _text(context, 'days', [
            '${routine.eatenDays}',
            '${routine.askedDays}',
          ]),
          style: InkText.row,
        ),
        Text(
          _text(context, 'days_unit'),
          style: InkText.caption.copyWith(color: muted),
        ),
      ],
    );
  }

  /// The size, and when the offer comes: a clock time, or for a routine that
  /// follows the wake-up how long after getting up the meal usually is.
  String _detail(BuildContext context) {
    final carbs = '${routine.carbs.round()}';
    if (routine.afterWakeMinutes case final afterWake?) {
      return _text(context, 'detail_wake', [carbs, '$afterWake']);
    }
    return _text(context, 'detail', [
      carbs,
      _clock(routine.minuteOfDay - lead.inMinutes),
    ]);
  }

  /// The weekdays it holds on, Monday first, or that it holds every day.
  String _weekdays(BuildContext context) {
    if (routine.weekdays.length == MealRoutine.everyDay.length) {
      return _text(context, 'every_day');
    }
    final sorted = routine.weekdays.toList()..sort();
    return sorted
        .map((weekday) => Locales.string(context, 'date.weekday.$weekday'))
        .join(' ');
  }

  /// The name the user gave it, else home, else the distance from there.
  String _place(BuildContext context) {
    final from = home;
    if (name case final name?) {
      return name;
    }
    if (from == null) {
      return _text(context, 'same_place');
    }
    return from.isNear(routine.place)
        ? _text(context, 'home')
        : routine.place.distanceText(context, from);
  }

  String _text(
    BuildContext context,
    String key, [
    List<String> params = const [],
  ]) => Locales.string(
    context,
    'profile.pre_bolus.routines.$key',
    params: params,
  );

  String _clock(int minute) {
    final ofDay = minute % Duration.minutesPerDay;
    return '${ofDay ~/ 60}:${'${ofDay % 60}'.padLeft(2, '0')}';
  }
}

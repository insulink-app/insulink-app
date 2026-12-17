import 'package:flutter/material.dart';
import 'package:insulink/src/injection/pre_bolus/meal_place.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:intl/intl.dart';

/// One routine: when, where, how much, and how many days it rests on. The time
/// keeps to its column and shrinks rather than wraps under a large system font.
class RoutineRow extends StatelessWidget {
  const RoutineRow(this.routine, {super.key, required this.lead, this.home});

  final MealRoutine routine;
  final Duration lead;
  final MealPlace? home;

  static const double _timeWidth = 84;

  @override
  Widget build(BuildContext context) {
    final muted = context.ink.muted;
    return MergeSemantics(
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
        Text(
          _text(context, 'detail', [
            '${routine.carbs.round()}',
            _clock(routine.minuteOfDay - lead.inMinutes),
          ]),
          style: InkText.label.copyWith(color: muted),
        ),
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

  /// Home by name, anywhere else by its distance from there: the app knows no
  /// other names, and asking a map service for one would tell it the place.
  String _place(BuildContext context) {
    final from = home;
    if (from == null) {
      return _text(context, 'same_place');
    }
    if (from.isNear(routine.place)) {
      return _text(context, 'home');
    }
    final kilometres = from.metersTo(routine.place) / 1000;
    final format = NumberFormat.decimalPatternDigits(
      locale: Localizations.localeOf(context).languageCode,
      decimalDigits: kilometres < 10 ? 1 : 0,
    );
    return _text(context, 'away', [format.format(kilometres)]);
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

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// The user's day as one line with their meals on it: where a circle sits is
/// when they usually eat, its area how many carbs.
///
/// Only a picture of the rows below it, so it stays out of the semantics. The
/// hours are painted with the line rather than laid out under it, because the
/// settings page asks for intrinsic heights, which a `LayoutBuilder` refuses.
class RoutineDayLine extends StatelessWidget {
  const RoutineDayLine(this.routines, {super.key});

  final List<MealRoutine> routines;

  static const double _axisHeight = 16;
  static const List<int> _hours = [6, 12, 18, _lastHour];
  static const int _lastHour = 24;

  /// Morning starts at six, or earlier for somebody who eats earlier.
  int get _firstHour => routines.fold(
    _hours.first,
    (first, routine) => min(first, routine.minuteOfDay ~/ 60),
  );

  double _fraction(double hour) =>
      (hour - _firstHour) / (_lastHour - _firstHour);

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return ExcludeSemantics(
      child: SizedBox(
        width: double.infinity,
        height: _DayLinePainter.lineHeight + scaler.scale(_axisHeight),
        child: CustomPaint(
          painter: _DayLinePainter(
            colors: context.ink,
            scaler: scaler,
            meals: [
              for (final routine in routines)
                (at: _fraction(routine.minuteOfDay / 60), carbs: routine.carbs),
            ],
            hours: [
              for (final hour in _hours)
                (at: _fraction(hour.toDouble()), label: _label(context, hour)),
            ],
          ),
        ),
      ),
    );
  }

  String _label(BuildContext context, int hour) => Locales.string(
    context,
    'profile.pre_bolus.routines.hour',
    params: ['$hour'],
  );
}

class _DayLinePainter extends CustomPainter {
  const _DayLinePainter({
    required this.colors,
    required this.scaler,
    required this.meals,
    required this.hours,
  });

  final InsulinkColors colors;
  final TextScaler scaler;
  final List<({double at, double carbs})> meals;
  final List<({double at, String label})> hours;

  static const double lineHeight = 56;
  static const double _track = 4;
  static const double _ring = 3;

  /// Radius per square root of a gram, so twice the carbs is twice the area.
  static const double _radiusPerRootGram = 2.1;
  static const double _smallest = 8;
  static const double _largest = 24;

  @override
  void paint(Canvas canvas, Size size) {
    _paintTrack(canvas, size.width);
    for (final meal in _biggestFirst) {
      _paintMeal(canvas, size.width, meal);
    }
    for (final hour in hours) {
      _paintHour(canvas, size.width, hour);
    }
  }

  void _paintTrack(Canvas canvas, double width) {
    canvas.drawRRect(
      RRect.fromLTRBR(
        0,
        (lineHeight - _track) / 2,
        width,
        (lineHeight + _track) / 2,
        const Radius.circular(_track / 2),
      ),
      Paint()..color = colors.line,
    );
  }

  void _paintMeal(
    Canvas canvas,
    double width,
    ({double at, double carbs}) meal,
  ) {
    final radius = (_radiusPerRootGram * sqrt(meal.carbs)).clamp(
      _smallest,
      _largest,
    );
    final center = Offset(
      (meal.at * width).clamp(radius, width - radius),
      lineHeight / 2,
    );
    canvas
      ..drawCircle(center, radius + _ring, Paint()..color = colors.panel)
      ..drawCircle(center, radius, Paint()..color = colors.accent);
  }

  /// Centred under its spot on the line, the outer two flush with its ends.
  void _paintHour(
    Canvas canvas,
    double width,
    ({double at, String label}) hour,
  ) {
    final text = TextPainter(
      text: TextSpan(
        text: hour.label,
        style: InkText.axis.copyWith(color: colors.muted),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final left = (hour.at * width - text.width / 2).clamp(
      0.0,
      max<double>(0, width - text.width),
    );
    text
      ..paint(canvas, Offset(left, lineHeight))
      ..dispose();
  }

  /// So a small meal close to a big one lies on it and not under it.
  List<({double at, double carbs})> get _biggestFirst =>
      [...meals]..sort((one, other) => other.carbs.compareTo(one.carbs));

  @override
  bool shouldRepaint(_DayLinePainter old) => true;
}

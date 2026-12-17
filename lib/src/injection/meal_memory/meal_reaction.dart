import 'dart:math';

import 'package:insulink/src/nutrition/meal/meal.dart';

/// How glucose went after a logged [meal] (`docs/MEAL_MEMORY.md`). Only what
/// was measured: it says nothing about which dose would have been right.
class MealReaction {
  const MealReaction._({
    required this.meal,
    required this.units,
    required this.start,
    required this.peak,
    required this.peakAfter,
    required this.lowest,
    required this.watched,
  });

  /// How long a meal is followed, unless the next carbs end it earlier.
  static const window = Duration(hours: 3);

  /// Less than this tells nothing about a meal.
  static const _shortest = Duration(minutes: 60);

  /// A longer hole in the readings could hide the peak or a low.
  static const _longestGap = 30;

  /// Carbs that start a reaction of their own, a treated low included.
  static const double _nextCarbs = 10;

  final Meal meal;

  /// The meal's insulin with the later parts of its split bolus.
  final double units;
  final int start;
  final int peak;
  final Duration peakAfter;
  final int lowest;

  /// How long the readings were followed.
  final Duration watched;

  /// The end of the time [meal] can be followed for: the next carbs in [log]
  /// end it, so a treated low still shows but not the rise after it.
  static DateTime endFor(Meal meal, List<Meal> log) => log
      .where((other) => other.carbs >= _nextCarbs)
      .map((other) => other.time)
      .where((time) => time.isAfter(meal.time))
      .fold(
        meal.time.add(window),
        (end, time) => time.isBefore(end) ? time : end,
      );

  /// Null when [readings] (mg/dL by epoch minute) do not cover the time up to
  /// [end] closely enough.
  static MealReaction? read(
    Meal meal,
    List<Meal> log,
    Map<int, int> readings,
    DateTime end,
  ) {
    final from = _minute(meal.time);
    final to = _minute(end);
    final minutes = readings.keys
        .where((minute) => minute >= from && minute <= to)
        .toList();
    if (to - from < _shortest.inMinutes || !_covers(minutes, from, to)) {
      return null;
    }
    final values = {for (final minute in minutes) minute: readings[minute]!};
    final peak = values.values.reduce(max);
    final peakMinute = minutes.firstWhere((minute) => values[minute] == peak);
    return MealReaction._(
      meal: meal,
      units: log
          .where((other) => other.splitOf == meal.logKey)
          .fold(meal.bolus, (sum, part) => sum + part.bolus),
      start: values[minutes.first]!,
      peak: peak,
      peakAfter: Duration(minutes: peakMinute - from),
      lowest: values.values.reduce(min),
      watched: Duration(minutes: to - from),
    );
  }

  /// Whether no hole from [from] over [minutes] to [to] is too long.
  static bool _covers(List<int> minutes, int from, int to) {
    var previous = from;
    for (final minute in [...minutes, to]) {
      if (minute - previous > _longestGap) {
        return false;
      }
      previous = minute;
    }
    return minutes.isNotEmpty;
  }

  static int _minute(DateTime time) => time.millisecondsSinceEpoch ~/ 60000;
}

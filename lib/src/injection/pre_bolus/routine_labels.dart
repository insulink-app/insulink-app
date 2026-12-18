import 'package:flutter/widgets.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/place_distance_text.dart';

/// The words a routine is shown with, shared by its row and its sheet.
class RoutineLabels {
  const RoutineLabels(this.routine, {this.name, this.home});

  final MealRoutine routine;

  /// The name the user gave its place, if any.
  final String? name;

  /// Where the user sleeps, which unnamed places are measured from.
  final GeoPlace? home;

  /// The usual start of the meal.
  String get time => clock(routine.minuteOfDay);

  /// The name the user gave it, else home, else the distance from there.
  String place(BuildContext context) {
    final from = home;
    if (name case final name?) {
      return name;
    }
    if (from == null) {
      return text(context, 'same_place');
    }
    return from.isNear(routine.place)
        ? text(context, 'home')
        : routine.place.distanceText(context, from);
  }

  String text(
    BuildContext context,
    String key, [
    List<String> params = const [],
  ]) => Locales.string(
    context,
    'profile.pre_bolus.routines.$key',
    params: params,
  );

  String clock(int minute) {
    final ofDay = minute % Duration.minutesPerDay;
    return '${ofDay ~/ 60}:${'${ofDay % 60}'.padLeft(2, '0')}';
  }
}

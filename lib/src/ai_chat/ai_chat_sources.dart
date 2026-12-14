import 'dart:collection';

import 'package:flutter/widgets.dart';
import 'package:insulink/src/cgm/cgm_controller.dart';
import 'package:insulink/src/google_health/google_health_models.dart';
import 'package:insulink/src/google_health/google_health_state.dart';
import 'package:insulink/src/hba1c/hba1c_entry.dart';
import 'package:insulink/src/hba1c/hba1c_state.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';
import 'package:insulink/src/sport/activity/sport_activity_state.dart';
import 'package:insulink/src/sport/sport_models.dart';
import 'package:insulink/src/sport/sport_state.dart';
import 'package:insulink/src/sport/training_state.dart';
import 'package:provider/provider.dart';

/// Every value the chat summarises, read once from the providers when a
/// question is sent: the glucose archive, meals with their bolus, daily
/// activity, workouts, sleep and resting pulse, weight and HbA1c.
class AiChatSources {
  const AiChatSources({
    required this.archive,
    required this.meals,
    required this.activityDays,
    required this.workouts,
    required this.healthDays,
    required this.weights,
    required this.hba1c,
    required this.now,
  });

  /// From the providers above [context], glucose over the last [history].
  factory AiChatSources.of(BuildContext context) => AiChatSources(
    archive: context.read<CgmController>().archiveSince(history),
    meals: context.read<MealState>().meals,
    activityDays: context.read<SportActivityState>().activityArchive,
    workouts: context.read<TrainingState>().sessions,
    healthDays: context.read<GoogleHealthState>().archive,
    weights: context.read<SportState>().weights,
    hba1c: context.read<Hba1cState>().entries,
    now: DateTime.now(),
  );

  /// How far back the daily summary reaches: about three years keep the
  /// request well under the server's 512 KB.
  static const history = Duration(days: 1095);

  /// Glucose in mg/dL keyed by epoch minute.
  final SplayTreeMap<int, int> archive;
  final List<Meal> meals;
  final List<DailyActivity> activityDays;
  final List<WorkoutSession> workouts;
  final List<GoogleHealthDay> healthDays;
  final List<WeightEntry> weights;
  final List<Hba1cEntry> hba1c;
  final DateTime now;

  DateTime get from => now.subtract(history);
}

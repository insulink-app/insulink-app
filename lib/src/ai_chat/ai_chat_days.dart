import 'dart:collection';

import 'package:insulink/src/ai_chat/ai_chat_glucose.dart';
import 'package:insulink/src/ai_chat/ai_chat_sources.dart';

/// One row per local calendar day over [AiChatSources.history], each holding
/// only what was recorded that day: glucose figures, carbohydrates, bolus and
/// meal count, steps and active calories, workouts, sleep and resting pulse,
/// weight. Oldest first.
class AiChatDays {
  const AiChatDays(this.sources);

  final AiChatSources sources;

  List<Map<String, Object>> toJson() {
    final rows = SplayTreeMap<String, Map<String, Object>>();
    _addGlucose(rows);
    _addMeals(rows);
    _addActivity(rows);
    _addWorkouts(rows);
    _addHealth(rows);
    _addWeights(rows);
    return [
      for (final entry in rows.entries) {'date': entry.key, ...entry.value},
    ];
  }

  /// `yyyy-MM-dd` of a local moment, the same key the health archives use.
  String _dateKey(DateTime moment) =>
      moment.toLocal().toIso8601String().substring(0, 10);

  bool _inWindow(DateTime moment) => !moment.isBefore(sources.from);

  Map<String, Object> _row(Map<String, Map<String, Object>> rows, String key) =>
      rows.putIfAbsent(key, () => {});

  void _addGlucose(Map<String, Map<String, Object>> rows) {
    final byDay = <String, List<int>>{};
    for (final entry in sources.archive.entries) {
      final moment = DateTime.fromMillisecondsSinceEpoch(
        entry.key * Duration.millisecondsPerMinute,
      );
      byDay.putIfAbsent(_dateKey(moment), () => []).add(entry.value);
    }
    for (final day in byDay.entries) {
      _row(rows, day.key)['glucose'] = AiChatGlucose(day.value).toJson();
    }
  }

  void _addMeals(Map<String, Map<String, Object>> rows) {
    for (final meal in sources.meals.where((meal) => _inWindow(meal.time))) {
      final row = _row(rows, _dateKey(meal.time));
      row['carbs_g'] = _sum(row['carbs_g'], meal.carbs);
      row['bolus_u'] = _sum(row['bolus_u'], meal.bolus);
      row['meals'] = (row['meals'] as int? ?? 0) + 1;
    }
  }

  void _addActivity(Map<String, Map<String, Object>> rows) {
    for (final day in sources.activityDays) {
      if (day.steps > 0) {
        _row(rows, day.dateKey)['steps'] = day.steps;
      }
      if (day.calories > 0) {
        _row(rows, day.dateKey)['active_kcal'] = day.calories.round();
      }
    }
  }

  void _addWorkouts(Map<String, Map<String, Object>> rows) {
    for (final session in sources.workouts) {
      final start = DateTime.fromMillisecondsSinceEpoch(session.startedAtMs);
      if (_inWindow(start)) {
        final row = _row(rows, _dateKey(start));
        row['workouts'] = (row['workouts'] as int? ?? 0) + 1;
        row['workout_sets'] =
            (row['workout_sets'] as int? ?? 0) + session.sets.length;
      }
    }
  }

  void _addHealth(Map<String, Map<String, Object>> rows) {
    for (final day in sources.healthDays) {
      final values = {
        'sleep_min': ?day.sleepMinutes,
        'resting_hr': ?day.restingHr,
        'respiratory_rate': ?day.respiratoryRate,
      };
      if (values.isNotEmpty) {
        _row(rows, day.dateKey).addAll(values);
      }
    }
  }

  void _addWeights(Map<String, Map<String, Object>> rows) {
    for (final weight in sources.weights) {
      final moment = DateTime.fromMillisecondsSinceEpoch(weight.atEpochMs);
      _row(rows, _dateKey(moment))['weight_kg'] = weight.kg;
    }
  }

  /// Adds to a running total, kept to one decimal.
  double _sum(Object? total, double amount) =>
      (((total as double? ?? 0) + amount) * 10).round() / 10;
}

import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/ai_chat/ai_chat_context.dart';
import 'package:insulink/src/ai_chat/ai_chat_sources.dart';
import 'package:insulink/src/google_health/google_health_models.dart';
import 'package:insulink/src/hba1c/hba1c_entry.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/sport/sport_models.dart';

/// The chat's data summary: one row per day holding only what was recorded,
/// glucose figures against 70 to 180, and the hour-of-day profile.
void main() {
  final now = DateTime(2026, 12, 14, 12);
  final morning = DateTime(2026, 12, 13, 8);

  int epochMinute(DateTime moment) =>
      moment.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;

  AiChatSources sources() => AiChatSources(
    archive: SplayTreeMap.of({
      epochMinute(morning): 60,
      epochMinute(morning.add(const Duration(minutes: 5))): 120,
      epochMinute(morning.add(const Duration(minutes: 10))): 200,
      epochMinute(morning.add(const Duration(minutes: 15))): 140,
    }),
    meals: [
      Meal(time: morning, carbs: 40, glucoseMgdl: 120, bolus: 4, entries: []),
      Meal(
        time: morning.add(const Duration(hours: 5)),
        carbs: 25.5,
        glucoseMgdl: 140,
        bolus: 2.5,
        entries: [],
      ),
      Meal(
        time: now.subtract(const Duration(days: 2000)),
        carbs: 90,
        glucoseMgdl: 100,
        bolus: 9,
        entries: [],
      ),
    ],
    activityDays: const [
      DailyActivity(
        dateKey: '2026-12-12',
        steps: 8000,
        distanceKm: 6,
        calories: 310.4,
      ),
    ],
    workouts: const [],
    healthDays: const [
      GoogleHealthDay(dateKey: '2026-12-13', sleepMinutes: 420, restingHr: 58),
    ],
    weights: const [],
    hba1c: [
      Hba1cEntry(atEpochMs: morning.millisecondsSinceEpoch, percent: 6.8),
    ],
    now: now,
  );

  test('a day row carries glucose, meals and sleep of that day only', () {
    final json = AiChatContext(sources: sources(), therapy: {}).toJson();
    final days = json['days'] as List<Map<String, Object>>;
    expect(days.map((day) => day['date']), ['2026-12-12', '2026-12-13']);
    expect(days.first, {
      'date': '2026-12-12',
      'steps': 8000,
      'active_kcal': 310,
    });
    final day = days.last;
    expect(day['glucose'], {
      'mean': 130,
      'min': 60,
      'max': 200,
      'tir_pct': 50,
      'below_pct': 25,
      'above_pct': 25,
      'readings': 4,
    });
    expect(day['carbs_g'], 65.5);
    expect(day['bolus_u'], 6.5);
    expect(day['meals'], 2);
    expect(day['sleep_min'], 420);
    expect(day['resting_hr'], 58);
  });

  test('glucose by hour averages each local hour, null without readings', () {
    final json = AiChatContext(sources: sources(), therapy: {}).toJson();
    final hours = json['glucose_by_hour'] as List<int?>;
    expect(hours, hasLength(24));
    expect(hours[8], 130);
    expect(hours[9], isNull);
    expect(json['hba1c'], [
      {'date': '2026-12-13', 'percent': 6.8},
    ]);
  });
}

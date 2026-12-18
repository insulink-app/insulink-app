import 'package:flutter/material.dart';
import 'package:insulink/src/base/empty_state.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/nutrition/hydration/nutrition_models.dart';
import 'package:insulink/src/nutrition/hydration/nutrition_state.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';
import 'package:insulink/src/nutrition/stats/nutrition_tile.dart';
import 'package:insulink/src/nutrition/stats/pump_bolus_history.dart';
import 'package:insulink/src/sport/daily_history/daily_history_view.dart';
import 'package:insulink/src/sport/daily_history/daily_metric.dart';
import 'package:provider/provider.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// History of a nutrition box (carbs, protein, fat, kcal, bolus, water, meals) in the
/// shared daily-history layout. Carbs, protein, kcal and water are measured
/// against their goals from the nutrition settings; fat, bolus and meals have
/// none. Reached by tapping a stat box.
///
/// The bolus box also counts the account's pump boluses that no meal carries
/// ([PumpBolusHistory]), so its history reaches back as far as the pod's does
/// even where the meal log is shorter.
class NutritionDetailPage extends StatefulWidget {
  const NutritionDetailPage({super.key, required this.tile});

  final NutritionTile tile;

  @override
  State<NutritionDetailPage> createState() => _NutritionDetailPageState();
}

class _NutritionDetailPageState extends State<NutritionDetailPage> {
  PumpBolusHistory _pumpBoluses = const PumpBolusHistory();

  NutritionTile get tile => widget.tile;

  @override
  void initState() {
    super.initState();
    if (tile == NutritionTile.bolus) {
      PumpBolusHistory.load().then(_showPumpBoluses);
    }
  }

  void _showPumpBoluses(PumpBolusHistory history) {
    if (mounted) {
      setState(() => _pumpBoluses = history);
    }
  }

  /// All days that have data, ascending, aggregated for this box.
  List<DailyValue> _series(MealState meals, NutritionState hydration) {
    final byDay = <DateTime, double>{};
    if (tile == NutritionTile.water) {
      for (final entry in hydration.entries) {
        final day = DateUtils.dateOnly(
          DateTime.fromMillisecondsSinceEpoch(entry.atEpochMs),
        );
        byDay[day] = (byDay[day] ?? 0) + entry.ml / 1000;
      }
    } else {
      for (final meal in meals.meals) {
        final day = DateUtils.dateOnly(meal.time);
        byDay[day] = (byDay[day] ?? 0) + _mealValue(meal);
      }
      _addPumpBoluses(byDay, meals.meals);
    }
    return [
      for (final entry in byDay.entries) (date: entry.key, value: entry.value),
    ]..sort((first, second) => first.date.compareTo(second.date));
  }

  /// Adds the pump boluses no meal carries; only the bolus box has any.
  void _addPumpBoluses(Map<DateTime, double> byDay, List<Meal> meals) {
    for (final bolus in _pumpBoluses.uncoveredBy(meals)) {
      final day = DateUtils.dateOnly(bolus.at);
      byDay[day] = (byDay[day] ?? 0) + bolus.units;
    }
  }

  double _mealValue(Meal meal) => switch (tile) {
    NutritionTile.carbs => meal.carbs,
    NutritionTile.protein => meal.protein,
    NutritionTile.fat => meal.fat ?? 0,
    NutritionTile.kcal => meal.kcal ?? 0,
    NutritionTile.bolus => meal.bolus,
    NutritionTile.meals => 1.0,
    NutritionTile.water => 0.0,
  };

  DailyMetric _metric(NutritionState goals) => DailyMetric(
    format: (value) => switch (tile) {
      NutritionTile.bolus => value.toStringAsFixed(1),
      NutritionTile.water => formatLitres(value),
      _ => value.toStringAsFixed(0),
    },
    unit: switch (tile) {
      NutritionTile.carbs || NutritionTile.protein || NutritionTile.fat => 'g',
      NutritionTile.kcal => 'kcal',
      NutritionTile.bolus => 'E',
      NutritionTile.water => 'L',
      NutritionTile.meals => null,
    },
    goal: switch (tile) {
      NutritionTile.carbs => goals.carbsGoalG.toDouble(),
      NutritionTile.protein => goals.proteinGoalG.toDouble(),
      NutritionTile.kcal => goals.kcalGoal.toDouble(),
      NutritionTile.water => goals.goalLitres,
      NutritionTile.bolus || NutritionTile.meals || NutritionTile.fat => null,
    },
  );

  @override
  Widget build(BuildContext context) {
    final hydration = context.watch<NutritionState>();
    final days = _series(context.watch<MealState>(), hydration);
    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        title: LocaleText(nutritionTileLabelKey(tile)),
      ),
      body: days.isEmpty
          ? const EmptyState(
              icon: PhosphorIconsBold.chartLineUp,
              titleKey: 'nutrition.meals.empty',
              subtitleKey: 'nutrition.meals.empty_hint',
            )
          : DailyHistoryView(days: days, metric: _metric(hydration)),
    );
  }
}

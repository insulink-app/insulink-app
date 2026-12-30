import 'dart:async';

import 'package:flutter/material.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_journal.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_shade.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_detail_sheet.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';
import 'package:insulink/src/overview/eat_timer_panel.dart';
import 'package:provider/provider.dart';

/// The overview card between a bolus and the first bite: how long to wait, or
/// that it is time to eat (`docs/EAT_TIMER.md`). Renders nothing otherwise.
/// A tap opens the meal waited for.
///
/// Reads the store on a beat of its own, because the service isolate ends the
/// wait and cannot notify a widget.
class EatTimerCard extends StatefulWidget {
  const EatTimerCard({super.key});

  @override
  State<EatTimerCard> createState() => _EatTimerCardState();
}

class _EatTimerCardState extends State<EatTimerCard> {
  static const _store = EatTimerStore();
  static const Duration _beat = Duration(seconds: 5);

  late final Timer _refresh;
  EatTimer? _timer;

  @override
  void initState() {
    super.initState();
    _refresh = Timer.periodic(_beat, (_) => _reload());
    _reload();
  }

  @override
  void dispose() {
    _refresh.cancel();
    super.dispose();
  }

  /// Rebuilds only while there is something to count or to take away.
  Future<void> _reload() async {
    final timer = await _store.load();
    if (mounted && (timer != null || _timer != null)) {
      setState(() => _timer = timer);
    }
  }

  /// The user is eating: the timer and its notification both go, and the
  /// event log learns how long they really waited.
  Future<void> _dismiss() async {
    final timer = await _store.load();
    await _store.clear();
    await _reload();
    await const EatTimerShade().withdraw();
    if (timer != null) {
      await const EatTimerJournal().ended(timer, 'eating', DateTime.now());
    }
  }

  /// The logged meal the timer was started for. None for a record older than
  /// the key, or once the meal was deleted or moved to another time.
  Meal? _mealOf(EatTimer timer) {
    final key = timer.mealKey;
    if (key == null) {
      return null;
    }
    final meals = context.watch<MealState>().meals;
    return meals.where((meal) => meal.logKey == key).firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final timer = _timer;
    final now = DateTime.now();
    if (timer == null || timer.isOver(now)) {
      return const SizedBox.shrink();
    }
    final meal = _mealOf(timer);
    return EatTimerPanel(
      timer: timer,
      now: now,
      meal: meal,
      onEating: _dismiss,
      onOpen: meal == null ? null : () => showMealDetail(context, meal),
    );
  }
}

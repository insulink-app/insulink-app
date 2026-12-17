import 'package:flutter/material.dart';
import 'package:insulink/src/base/relative_day.dart';
import 'package:insulink/src/cgm/cgm_controller.dart';
import 'package:insulink/src/injection/meal_memory/meal_memory.dart';
import 'package:insulink/src/injection/meal_memory/meal_reaction.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';
import 'package:insulink/src/overview/glucose_display_format.dart';
import 'package:insulink/src/profile/glucose/profile_glucose_state.dart';
import 'package:insulink/src/sport/sport_format.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:provider/provider.dart';

/// Under the foods in the bolus calculator: when much the same was last eaten,
/// with how much insulin, and how glucose went. Empty when there is no such
/// meal. It only reports; the suggested dose does not depend on it.
class MealMemoryNote extends StatelessWidget {
  const MealMemoryNote({super.key, required this.draft});

  final Meal draft;

  @override
  Widget build(BuildContext context) {
    final reaction = MealMemory(
      log: context.watch<MealState>().meals,
      readings: context.read<CgmController>().archiveBetween,
    ).lastLike(draft);
    if (reaction == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(_eaten(context, reaction), style: InkText.label),
          Text(
            _glucose(context, reaction),
            style: InkText.label.copyWith(color: context.ink.muted),
          ),
        ],
      ),
    );
  }

  String _eaten(BuildContext context, MealReaction reaction) => Locales.string(
    context,
    'injection.memory.eaten',
    params: [
      RelativeDay(reaction.meal.time).label(context),
      sportDecimal(reaction.meal.carbs, 0),
      sportDecimal(reaction.units, 1),
    ],
  );

  String _glucose(BuildContext context, MealReaction reaction) {
    final glucose = context.watch<ProfileGlucoseState>();
    final format = GlucoseDisplayFormat(glucose);
    return Locales.string(
      context,
      'injection.memory.glucose',
      params: [
        format.value(reaction.start),
        format.value(reaction.peak),
        '${reaction.peakAfter.inMinutes}',
        format.value(reaction.lowest),
        '${reaction.watched.inMinutes}',
      ],
    );
  }
}

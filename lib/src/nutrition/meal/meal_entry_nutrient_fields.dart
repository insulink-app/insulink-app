import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/sport/sport_editable_number.dart';
import 'package:insulink/src/sport/sport_format.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// The nutrients of one food, each editable in place on a tap: the
/// carbohydrates large in a card of their own, since they set the dose, and
/// protein, fat and energy side by side under it.
class MealEntryNutrientFields extends StatelessWidget {
  const MealEntryNutrientFields({
    super.key,
    required this.entry,
    required this.onCarbs,
    required this.onProtein,
    required this.onFat,
    required this.onEnergy,
  });

  final MealEntry entry;
  final ValueChanged<double> onCarbs;
  final ValueChanged<double> onProtein;
  final ValueChanged<double> onFat;
  final ValueChanged<double> onEnergy;

  @override
  Widget build(BuildContext context) {
    final colors = context.ink;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [_carbsCard(colors), _otherNutrients(colors)],
    );
  }

  /// The carbohydrates on their own, large: the figure the dose follows.
  Widget _carbsCard(InsulinkColors colors) {
    return InkPanel(
      color: colors.ground,
      padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
      child: Row(
        children: [
          Expanded(
            child: LocaleText('nutrition.food.carbs', style: InkText.row),
          ),
          _number(
            'nutrition.food.carbs',
            'g',
            entry.carbs,
            999,
            onCarbs,
            style: InkText.bigValue.copyWith(fontSize: 28),
            width: 128,
          ),
        ],
      ),
    );
  }

  /// Protein, fat and energy side by side, parted by thin lines.
  Widget _otherNutrients(InsulinkColors colors) {
    final cells = [
      _cell(
        colors,
        'nutrition.food.protein',
        'g',
        entry.protein,
        999,
        onProtein,
      ),
      _cell(colors, 'nutrition.food.fat', 'g', entry.fat ?? 0, 999, onFat),
      _cell(
        colors,
        'nutrition.food.energy',
        'kcal',
        entry.kcal ?? 0,
        9999,
        onEnergy,
      ),
    ];
    return InkPanel(
      color: colors.ground,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          for (final (index, cell) in cells.indexed) ...[
            if (index > 0) Container(width: 1, height: 36, color: colors.line),
            Expanded(child: cell),
          ],
        ],
      ),
    );
  }

  /// A small muted label over the nutrient's editable value.
  Widget _cell(
    InsulinkColors colors,
    String labelKey,
    String unit,
    double value,
    double max,
    ValueChanged<double> onSubmit,
  ) {
    return Column(
      spacing: 4,
      children: [
        LocaleText(
          labelKey,
          style: InkText.caption.copyWith(color: colors.muted),
        ),
        _number(labelKey, unit, value, max, onSubmit),
      ],
    );
  }

  /// A nutrient's value with its unit, editable in place on a tap.
  Widget _number(
    String labelKey,
    String unit,
    double value,
    double max,
    ValueChanged<double> onSubmit, {
    TextStyle style = InkText.rowTitle,
    double width = 96,
  }) {
    return SportEditableNumber(
      key: ValueKey('$labelKey-$value'),
      valueText: '${sportDecimal(value, 0)} $unit',
      initial: value,
      min: 0,
      max: max,
      width: width,
      style: style,
      onSubmit: onSubmit,
    );
  }
}

import 'package:flutter/material.dart';
import 'package:insulink/src/base/action_buttons.dart';
import 'package:insulink/src/base/ink_sheet.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_entry_nutrient_fields.dart';
import 'package:insulink/src/sport/sport_format.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Opens the nutrients of one [entry] for correction. Every edit goes straight
/// to [onChanged]; the photo is a guess, so each figure can be typed over.
/// Corrected carbs scale the rest of the portion with them. [sourceKey] names
/// where the figures come from, and with [onRemove] the sheet offers to take
/// the food off its list.
Future<void> showMealEntryNutrients(
  BuildContext context,
  MealEntry entry,
  ValueChanged<MealEntry> onChanged, {
  String? sourceKey,
  VoidCallback? onRemove,
}) {
  return showInkSheet(
    context: context,
    builder: (_) => MealEntryNutrientsSheet(
      entry: entry,
      onChanged: onChanged,
      sourceKey: sourceKey,
      onRemove: onRemove,
    ),
  );
}

/// One food as a sheet: its name over the portion, its nutrients to type over
/// ([MealEntryNutrientFields]), and the remove button at the foot when the
/// list allows it.
class MealEntryNutrientsSheet extends StatefulWidget {
  const MealEntryNutrientsSheet({
    super.key,
    required this.entry,
    required this.onChanged,
    this.sourceKey,
    this.onRemove,
  });

  final MealEntry entry;
  final ValueChanged<MealEntry> onChanged;

  /// Locale key of the figures' origin ("from the packaging"), shown after the
  /// portion; null shows the portion alone.
  final String? sourceKey;

  /// Takes the food off the list it was opened from; null hides the button.
  final VoidCallback? onRemove;

  @override
  State<MealEntryNutrientsSheet> createState() =>
      _MealEntryNutrientsSheetState();
}

class _MealEntryNutrientsSheetState extends State<MealEntryNutrientsSheet> {
  late MealEntry _entry = widget.entry;

  /// The entry the other nutrients were last set on. Corrected carbs scale
  /// from it rather than from the previous carb edit, so repeated edits do
  /// not drift and a carb value of 0 does not lose the portion.
  late MealEntry _portion = widget.entry;

  void _change(MealEntry changed) {
    setState(() => _entry = changed);
    widget.onChanged(changed);
  }

  /// A hand-set nutrient other than carbs: the new basis for scaling.
  void _changePortion(MealEntry changed) {
    _portion = changed;
    _change(changed);
  }

  /// Closes the sheet first, so the list it covers changes in view.
  void _remove() {
    Navigator.of(context).pop();
    widget.onRemove!();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.ink;
    return InkSheet(
      title: _heading(context, colors),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          MealEntryNutrientFields(
            entry: _entry,
            onCarbs: (value) => _change(_portion.withCarbsScaled(value)),
            onProtein: (value) =>
                _changePortion(_entry.withNutrients(protein: value)),
            onFat: (value) => _changePortion(_entry.withNutrients(fat: value)),
            onEnergy: (value) =>
                _changePortion(_entry.withNutrients(kcal: value)),
          ),
          if (widget.onRemove != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: DangerActionButton(
                labelKey: 'nutrition.meals.entry_remove',
                icon: PhosphorIconsBold.trash,
                onPressed: _remove,
              ),
            ),
        ],
      ),
    );
  }

  /// The food's name over "120 g · from the packaging".
  Widget _heading(BuildContext context, InsulinkColors colors) {
    final source = widget.sourceKey;
    final portion = '${sportDecimal(_entry.amount, 0)} ${_entry.unit}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(
          _entry.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: InkText.bigValue.copyWith(fontSize: 20),
        ),
        Text(
          source == null
              ? portion
              : '$portion · ${Locales.string(context, source)}',
          style: InkText.caption.copyWith(color: colors.muted),
        ),
      ],
    );
  }
}

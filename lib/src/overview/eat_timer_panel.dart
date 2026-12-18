import 'package:flutter/material.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/sport/sport_format.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// What [EatTimerCard] draws: on the accent fill, so a wait cannot pass for
/// one more grey strip, with the time left as large as a tile's value.
class EatTimerPanel extends StatelessWidget {
  const EatTimerPanel({
    super.key,
    required this.timer,
    required this.now,
    required this.onEating,
    this.meal,
    this.onOpen,
  });

  final EatTimer timer;
  final DateTime now;
  final VoidCallback onEating;
  final Meal? meal;

  /// Opens [meal]; null when there is none to open.
  final VoidCallback? onOpen;

  bool get _waiting => timer.isWaiting(now);

  @override
  Widget build(BuildContext context) {
    final ink = context.ink;
    return Padding(
      padding: const EdgeInsets.only(bottom: InkSpace.panelMargin),
      child: Semantics(
        button: onOpen != null,
        hint: onOpen == null
            ? null
            : Locales.string(context, 'overview.eat_timer.open'),
        child: Material(
          color: ink.accentSoft,
          borderRadius: BorderRadius.circular(InkRadius.panel),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.all(InkSpace.panelPadding),
              child: _content(context, ink),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, InsulinkColors ink) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(context, ink),
        const SizedBox(height: 6),
        Text(
          _headline(context),
          style: InkText.bigValue.copyWith(color: ink.accentText),
        ),
        const SizedBox(height: 4),
        Text(_detail(context), style: InkText.label.copyWith(color: ink.text)),
        const SizedBox(height: InkSpace.tileGap),
        _footer(context, ink),
      ],
    );
  }

  Widget _heading(BuildContext context, InsulinkColors ink) {
    return Row(
      spacing: 8,
      children: [
        Icon(PhosphorIconsFill.forkKnife, size: 18, color: ink.accentText),
        Expanded(
          child: LocaleText(
            _waiting
                ? 'overview.eat_timer.label_waiting'
                : 'overview.eat_timer.label_now',
            style: InkText.row.copyWith(color: ink.accentText),
          ),
        ),
        if (onOpen != null)
          Icon(PhosphorIconsBold.caretRight, size: 18, color: ink.accentText),
      ],
    );
  }

  Widget _footer(BuildContext context, InsulinkColors ink) {
    return Row(
      spacing: InkSpace.tileGap,
      children: [
        Expanded(
          child: Text(
            _mealLine(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: InkText.caption.copyWith(color: ink.text),
          ),
        ),
        FilledButton(
          onPressed: onEating,
          child: LocaleText('overview.eat_timer.eating'),
        ),
      ],
    );
  }

  String _headline(BuildContext context) => _waiting
      ? Locales.string(
          context,
          'overview.eat_timer.waiting',
          params: ['${timer.minutesLeft(now)}'],
        )
      : Locales.string(context, 'overview.eat_timer.now');

  String _detail(BuildContext context) => _waiting
      ? Locales.string(
          context,
          'overview.eat_timer.waiting_detail',
          params: [DateFormat('HH:mm').format(timer.eatAt)],
        )
      : Locales.string(context, 'overview.eat_timer.now_detail');

  /// The foods by name, or the carbs of a meal typed in as a number.
  String _mealLine(BuildContext context) {
    final logged = meal;
    if (logged == null) {
      return '';
    }
    if (logged.entries.isNotEmpty) {
      return logged.entries.map((entry) => entry.name).join(', ');
    }
    return '${sportDecimal(logged.carbs, 0)} g '
        '${Locales.string(context, 'nutrition.stats.carbs')}';
  }
}

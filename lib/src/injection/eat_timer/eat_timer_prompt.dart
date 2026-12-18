import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_dialog.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Says the wait out loud the moment it starts, while the app is in front
/// (`docs/EAT_TIMER.md`, Unmissable). The pod confirms the dose after the
/// calculator has closed, so without this the wait only showed later as a card
/// nobody was looking at.
///
/// Holds the navigator the calculator was shown on rather than a context: the
/// calculator is gone by then, the navigator is not.
class EatTimerPrompt {
  const EatTimerPrompt(this._navigator);

  final NavigatorState? _navigator;

  /// Nothing while the app is in the background: the notification speaks
  /// there, and the overview card is waiting on the way back.
  void show(EatTimer timer) {
    final navigator = _navigator;
    final inFront =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (navigator == null || !navigator.mounted || !inFront) {
      return;
    }
    _dialog(navigator.context, timer).show(navigator.context);
  }

  InkDialog _dialog(BuildContext context, EatTimer timer) => InkDialog(
    icon: PhosphorIconsFill.forkKnife,
    title: Locales.string(
      context,
      'overview.eat_timer.prompt',
      params: ['${timer.minutesLeft(DateTime.now())}'],
    ),
    content: Text(
      Locales.string(
        context,
        'overview.eat_timer.waiting_detail',
        params: [DateFormat('HH:mm').format(timer.eatAt)],
      ),
      textAlign: TextAlign.center,
      style: InkText.body.copyWith(
        fontWeight: FontWeight.w400,
        color: context.ink.muted,
      ),
    ),
  );
}

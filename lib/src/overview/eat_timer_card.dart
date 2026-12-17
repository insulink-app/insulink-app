import 'dart:async';

import 'package:flutter/material.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/accent_colors.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// The overview strip between a bolus and the first bite: how long to wait, or
/// that it is time to eat (`docs/EAT_TIMER.md`). Renders nothing otherwise.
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

  Future<void> _dismiss() async {
    await _store.clear();
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final timer = _timer;
    final now = DateTime.now();
    if (timer == null || timer.isOver(now)) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.onSurface.withValues(alpha: 0.06)),
      ),
      child: Row(
        spacing: 8,
        children: [
          Icon(PhosphorIconsFill.forkKnife, size: 18, color: context.accent),
          Expanded(child: _text(timer, now, scheme)),
          TextButton(
            onPressed: _dismiss,
            child: LocaleText('overview.eat_timer.eating'),
          ),
        ],
      ),
    );
  }

  Widget _text(EatTimer timer, DateTime now, ColorScheme scheme) {
    final waiting = timer.isWaiting(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          waiting
              ? Locales.string(
                  context,
                  'overview.eat_timer.waiting',
                  params: ['${timer.minutesLeft(now)}'],
                )
              : Locales.string(context, 'overview.eat_timer.now'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        Text(
          waiting
              ? Locales.string(
                  context,
                  'overview.eat_timer.waiting_detail',
                  params: [DateFormat('HH:mm').format(timer.eatAt)],
                )
              : Locales.string(context, 'overview.eat_timer.now_detail'),
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:insulink/src/base/segmented_toggle.dart';
import 'package:insulink/src/injection/photo_revision.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/nutrition/meal/meal_time.dart';
import 'package:insulink/src/sport/sport_format.dart';
import 'package:insulink/src/theme/accent_colors.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Under the photo's foods: the estimate's second look at an earlier meal
/// (`docs/PHOTO_REVISION.md`). Says what the meal had instead, why, and how
/// much of the difference is still to arrive; the toggle below decides whether
/// that goes into this bolus.
///
/// Built like the absorption note above it, behind the list's own divider, so
/// it reads as one more conclusion from the photo. The choice names its own
/// consequence in grams, and once taken a line in the accent says what it did.
class PhotoRevisionNote extends StatelessWidget {
  const PhotoRevisionNote({
    super.key,
    required this.revision,
    required this.counted,
    required this.onChanged,
  });

  final PhotoRevision revision;
  final bool counted;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.ink;
    final muted = InkText.label.copyWith(color: colors.muted);
    final pending = revision.pendingCarbs();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Divider(height: 1, color: colors.border),
        const SizedBox(height: 12),
        Text(_verdict(context), style: InkText.label),
        const SizedBox(height: 2),
        if (revision.reason.isNotEmpty) Text(revision.reason, style: muted),
        Text(_pending(context, pending), style: muted),
        const SizedBox(height: 12),
        SegmentedToggle<bool>(
          semanticsLabel: Locales.string(
            context,
            'injection.photo.revision.choice',
          ),
          options: [
            (
              value: false,
              label: Locales.string(context, 'injection.photo.revision.leave'),
            ),
            (value: true, label: _count(context, pending)),
          ],
          selected: counted,
          onChanged: onChanged,
        ),
        _CountedLine(shown: counted, carbs: revision.carbs),
      ],
    );
  }

  /// Which meal, and what it had instead of what was logged.
  String _verdict(BuildContext context) => Locales.string(
    context,
    'injection.photo.revision.verdict',
    params: [
      revision.name,
      mealTimeLabel(revision.mealTime),
      sportDecimal(revision.carbs, 0),
      sportDecimal(revision.loggedCarbs, 0),
    ],
  );

  /// Why the choice is about fewer grams than the difference: the rest has
  /// arrived already.
  String _pending(BuildContext context, int pending) => Locales.string(
    context,
    pending > 0
        ? 'injection.photo.revision.pending_more'
        : 'injection.photo.revision.pending_less',
    params: ['${pending.abs()}'],
  );

  String _count(BuildContext context, int pending) => Locales.string(
    context,
    pending > 0
        ? 'injection.photo.revision.count_more'
        : 'injection.photo.revision.count_less',
    params: ['${pending.abs()}'],
  );
}

/// What switching the revision on did, in the accent like the pre-bolus
/// choice's note: the suggestion has it, and confirming corrects the log.
/// Folds in and out with [shown], without motion when the system asks for none.
class _CountedLine extends StatelessWidget {
  const _CountedLine({required this.shown, required this.carbs});

  final bool shown;
  final double carbs;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: shown ? _line(context) : const SizedBox(width: double.infinity),
    );
  }

  Widget _line(BuildContext context) {
    final accent = context.accent;
    return Padding(
      padding: const EdgeInsets.only(top: 12, left: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Icon(
            PhosphorIconsBold.clockCounterClockwise,
            size: 16,
            color: accent,
          ),
          Expanded(
            child: Text(
              Locales.string(
                context,
                'injection.photo.revision.counted',
                params: [sportDecimal(carbs, 0)],
              ),
              style: InkText.label.copyWith(color: accent),
            ),
          ),
        ],
      ),
    );
  }
}

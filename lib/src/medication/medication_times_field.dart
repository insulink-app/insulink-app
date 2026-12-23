import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// The times of day as pills: a tap changes one, its cross removes it, the last
/// pill adds another. The only one left has no cross, a plan needs a time.
class MedicationTimesField extends StatelessWidget {
  const MedicationTimesField({
    super.key,
    required this.phase,
    required this.onChanged,
  });

  final MedicationPhase phase;
  final ValueChanged<List<int>> onChanged;

  List<int> get _minutes => phase.minutes;

  static const _noon = 12 * 60;
  static const _evening = 20 * 60;

  /// Picks a time to put in place of [replaced], or to add. The same time twice
  /// is one dose.
  Future<void> _pick(BuildContext context, {int? replaced}) async {
    final start = replaced ?? (_minutes.last < _noon ? _evening : _noon);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: start ~/ 60, minute: start % 60),
    );
    if (picked == null) {
      return;
    }
    onChanged(
      {
        ..._minutes.where((minute) => minute != replaced),
        picked.hour * 60 + picked.minute,
      }.toList()..sort(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final minute in _minutes) _pill(context, minute),
        _add(context),
      ],
    );
  }

  Widget _pill(BuildContext context, int minute) {
    final colors = context.ink;
    return _face(
      color: colors.ground,
      children: [
        InkWell(
          onTap: () => _pick(context, replaced: minute),
          child: Container(
            height: 48,
            alignment: Alignment.center,
            padding: EdgeInsets.only(
              left: 18,
              right: _minutes.length > 1 ? 4 : 18,
            ),
            child: Text(phase.clock(minute), style: InkText.rowTitle),
          ),
        ),
        if (_minutes.length > 1)
          IconButton(
            tooltip:
                '${Locales.string(context, 'medication.remove_time')} '
                '${phase.clock(minute)}',
            constraints: const BoxConstraints.tightFor(width: 44, height: 48),
            icon: Icon(PhosphorIconsBold.x, size: 14, color: colors.muted),
            onPressed: () => onChanged([
              for (final kept in _minutes)
                if (kept != minute) kept,
            ]),
          ),
      ],
    );
  }

  Widget _add(BuildContext context) {
    final colors = context.ink;
    return _face(
      color: colors.accentSoft,
      children: [
        InkWell(
          onTap: () => _pick(context),
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Icon(
                  PhosphorIconsBold.plus,
                  size: 16,
                  color: colors.accentText,
                ),
                Text(
                  Locales.string(context, 'medication.add_time'),
                  style: InkText.row.copyWith(color: colors.accentText),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _face({required Color color, required List<Widget> children}) =>
      Material(
        color: color,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      );
}

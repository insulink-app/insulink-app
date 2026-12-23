import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// How today stands, open at the top of the page: how many doses are taken, and
/// what comes next.
class MedicationTodayHead extends StatelessWidget {
  const MedicationTodayHead({
    super.key,
    required this.doses,
    required this.now,
  });

  final List<MedicationDose> doses;
  final DateTime now;

  int get _taken =>
      doses.where((dose) => dose.statusAt(now) == DoseStatus.taken).length;

  @override
  Widget build(BuildContext context) {
    final colors = context.ink;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(
            Locales.string(
              context,
              'medication.progress',
              params: ['$_taken', '${doses.length}'],
            ),
            style: InkText.bigValue.copyWith(color: colors.text),
          ),
          Text(
            _next(context),
            style: InkText.body.copyWith(color: colors.muted),
          ),
        ],
      ),
    );
  }

  /// A waiting dose comes before the next one: that is the one to act on.
  String _next(BuildContext context) {
    final open = doses.where((dose) => dose.isOpen).firstOrNull;
    if (open == null) {
      return Locales.string(context, 'medication.all_done');
    }
    return Locales.string(
      context,
      open.statusAt(now) == DoseStatus.due
          ? 'medication.open_since'
          : 'medication.next_at',
      params: [open.clock],
    );
  }
}

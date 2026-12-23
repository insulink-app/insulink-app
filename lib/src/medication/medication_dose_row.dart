import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/medication/medication_dose.dart';
import 'package:insulink/src/medication/medication_dose_sheet.dart';
import 'package:insulink/src/medication/medication_pocket.dart';
import 'package:insulink/src/medication/medication_state.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// One of today's doses: its time, what it is, and the pocket that ticks it
/// off. A tap on the rest of the row opens every other answer.
class MedicationDoseRow extends StatelessWidget {
  const MedicationDoseRow({super.key, required this.dose, required this.now});

  final MedicationDose dose;
  final DateTime now;

  DoseStatus get _status => dose.statusAt(now);

  Future<void> _toggle(BuildContext context) {
    HapticFeedback.lightImpact();
    return context.read<MedicationState>().note(
      [dose],
      dose.isOpen
          ? MedicationIntake(atMs: DateTime.now().millisecondsSinceEpoch)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.ink;
    return InkWell(
      onTap: () => showMedicationDoseSheet(context, dose),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            spacing: 14,
            children: [
              Text(
                dose.clock,
                style: InkText.section.copyWith(
                  color: dose.isOpen ? colors.text : colors.muted,
                ),
              ),
              Expanded(child: _texts(context, colors)),
              _tick(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _texts(BuildContext context, InsulinkColors colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    spacing: 3,
    children: [
      Text(
        dose.medication.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: InkText.rowTitle.copyWith(color: colors.text),
      ),
      Text(
        _detail(context),
        style: InkText.label.copyWith(
          color: _status == DoseStatus.due ? colors.high : colors.muted,
        ),
      ),
    ],
  );

  String _detail(BuildContext context) {
    final note = switch (_status) {
      DoseStatus.upcoming => null,
      DoseStatus.due => Locales.string(context, 'medication.open'),
      DoseStatus.skipped => Locales.string(context, 'medication.skipped'),
      DoseStatus.taken => Locales.string(
        context,
        'medication.taken_at',
        params: [DateFormat('HH:mm').format(dose.intake!.at)],
      ),
    };
    return note == null ? dose.phase.dose : '${dose.phase.dose}, $note';
  }

  /// A node of its own with its own tap, or a screen reader would only find the
  /// row around it.
  Widget _tick(BuildContext context) => Semantics(
    container: true,
    onTap: () => _toggle(context),
    button: true,
    checked: _status == DoseStatus.taken,
    label: '${Locales.string(context, 'medication.taken')}: ${dose.label}',
    excludeSemantics: true,
    child: InkResponse(
      onTap: () => _toggle(context),
      radius: 28,
      child: SizedBox.square(
        dimension: 52,
        child: Center(child: MedicationPocket(status: _status, size: 34)),
      ),
    ),
  );
}

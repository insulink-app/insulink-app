import 'package:flutter/material.dart';
import 'package:insulink/src/alert/alert.dart';
import 'package:insulink/src/base/confirm_delete.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/key_value_row.dart';
import 'package:insulink/src/base/list_row.dart';
import 'package:insulink/src/base/section_header.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_state.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:insulink/src/theme/status_colors.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

/// Below the editor's fields: how the dose went so far, and the two ways to end
/// a medication. Stopping keeps it with its history, deleting is for a mistake.
class MedicationEditorFooter extends StatelessWidget {
  const MedicationEditorFooter({super.key, required this.medication});

  final Medication medication;

  @override
  Widget build(BuildContext context) {
    final ground = context.ink.ground;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (medication.phases.length > 1) ...[
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: SectionHeader(titleKey: 'medication.history', topGap: 0),
          ),
          InkPanel.list(color: ground, rows: _history(context)),
          const SizedBox(height: 18),
        ],
        InkPanel.list(color: ground, rows: _endings(context)),
      ],
    );
  }

  /// Newest dose first.
  List<Widget> _history(BuildContext context) {
    final date = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    );
    return [
      for (final phase in medication.phases.reversed)
        KeyValueRow(
          label: Locales.string(
            context,
            'medication.from_day',
            params: [date.format(phase.from)],
          ),
          value: '${phase.dose}, ${phase.times}',
        ),
    ];
  }

  List<Widget> _endings(BuildContext context) => [
    if (!medication.isStopped)
      ListRow(
        icon: PhosphorIconsBold.stop,
        title: Locales.string(context, 'medication.stop'),
        tone: ListRowTone.danger,
        onTap: () => _confirmStop(context),
      ),
    ListRow(
      icon: PhosphorIconsBold.trash,
      title: Locales.string(context, 'alert.delete'),
      tone: ListRowTone.danger,
      onTap: () => confirmDelete(
        context,
        messageKey: 'medication.delete_confirm',
        onConfirm: () => _end(context, (state) => state.remove(medication)),
      ),
    ),
  ];

  void _confirmStop(BuildContext context) => Alert(
    icon: PhosphorIconsBold.stop,
    iconColor: context.danger,
    description: 'medication.stop_confirm',
    cancelButton: true,
    confirmButtonText: 'medication.stop',
    confirmButtonColor: Theme.of(context).colorScheme.error,
    callback: () => _end(
      context,
      (state) => state.save(medication.stopped(DateTime.now())),
    ),
  ).show(context);

  /// Closes the editor with the medication it showed.
  void _end(
    BuildContext context,
    Future<void> Function(MedicationState) change,
  ) {
    if (!context.mounted) {
      return;
    }
    change(context.read<MedicationState>());
    Navigator.of(context).pop();
  }
}

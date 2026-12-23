import 'package:flutter/material.dart';
import 'package:insulink/src/base/empty_state.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/section_header.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_blister.dart';
import 'package:insulink/src/medication/medication_clock.dart';
import 'package:insulink/src/medication/medication_dose_row.dart';
import 'package:insulink/src/medication/medication_editor_sheet.dart';
import 'package:insulink/src/medication/medication_plan_row.dart';
import 'package:insulink/src/medication/medication_reminder_notice.dart';
import 'package:insulink/src/medication/medication_state.dart';
import 'package:insulink/src/medication/medication_today_head.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

/// The medications: today's doses to tick off, the last week as a blister pack,
/// and the plan behind both. "+" adds a medication.
class MedicationPage extends StatelessWidget {
  const MedicationPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MedicationState>();
    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        title: const LocaleText('medication._'),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'medication-add',
        tooltip: Locales.string(context, 'medication.add'),
        onPressed: () => showMedicationEditor(context),
        child: const Icon(PhosphorIconsBold.plus),
      ),
      body: state.schedule.medications.isEmpty
          ? const EmptyState(
              icon: PhosphorIconsBold.pill,
              titleKey: 'medication.empty',
              subtitleKey: 'medication.empty_hint',
            )
          : MedicationClock(builder: (_, now) => _content(state, now)),
    );
  }

  Widget _content(MedicationState state, DateTime now) {
    final today = state.schedule.dosesOn(now);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 120),
      children: [
        if (state.active.any((medication) => medication.remind))
          const MedicationReminderNotice(),
        if (today.isNotEmpty) ...[
          MedicationTodayHead(doses: today, now: now),
          InkPanel.list(
            rows: [
              for (final dose in today)
                MedicationDoseRow(
                  key: ValueKey(dose.key),
                  dose: dose,
                  now: now,
                ),
            ],
          ),
        ],
        _header('medication.week'),
        MedicationBlister(schedule: state.schedule, now: now),
        ..._plan('medication.plan', state.active, now),
        ..._plan('medication.stopped', state.stopped, now),
      ],
    );
  }

  Widget _header(String titleKey) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: SectionHeader(titleKey: titleKey),
  );

  List<Widget> _plan(
    String titleKey,
    List<Medication> medications,
    DateTime now,
  ) => [
    if (medications.isNotEmpty) ...[
      _header(titleKey),
      InkPanel.list(
        rows: [
          for (final medication in medications)
            MedicationPlanRow(medication: medication, now: now),
        ],
      ),
    ],
  ];
}

import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/ink_sheet.dart';
import 'package:insulink/src/base/labeled_field.dart';
import 'package:insulink/src/base/list_row.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/medication/medication.dart';
import 'package:insulink/src/medication/medication_editor_footer.dart';
import 'package:insulink/src/medication/medication_state.dart';
import 'package:insulink/src/medication/medication_times_field.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

/// Adds a medication, or edits [existing].
Future<void> showMedicationEditor(
  BuildContext context, {
  Medication? existing,
}) => showInkSheet(
  context: context,
  builder: (_) => MedicationEditorSheet(existing: existing),
);

/// Name, dose, times, start and reminder in one sheet. For a medication already
/// in the plan also its earlier doses and the ways to end it.
class MedicationEditorSheet extends StatefulWidget {
  const MedicationEditorSheet({super.key, this.existing});

  final Medication? existing;

  @override
  State<MedicationEditorSheet> createState() => _MedicationEditorSheetState();
}

class _MedicationEditorSheetState extends State<MedicationEditorSheet> {
  late final Medication? _existing = widget.existing;
  late final _name = TextEditingController(text: _existing?.name);
  late final _dose = TextEditingController(text: _existing?.phases.last.dose);
  late List<int> _minutes = _existing?.phases.last.minutes ?? const [8 * 60];
  late DateTime _start = _existing?.start ?? DateUtils.dateOnly(DateTime.now());
  late bool _remind = _existing?.remind ?? true;

  @override
  void initState() {
    super.initState();
    _name.addListener(_refresh);
    _dose.addListener(_refresh);
  }

  @override
  void dispose() {
    _name.dispose();
    _dose.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  bool get _complete =>
      _name.text.trim().isNotEmpty && _dose.text.trim().isNotEmpty;

  MedicationPhase get _draft =>
      MedicationPhase(from: _start, dose: _dose.text.trim(), minutes: _minutes);

  /// The start cannot pass the first change of dose; those days are history.
  DateTime get _latestStart {
    final now = DateTime.now();
    final phases = _existing?.phases ?? const [];
    return phases.length > 1
        ? DateUtils.addDaysToDate(phases[1].from, -1)
        : DateTime(now.year + 1, now.month, now.day);
  }

  Future<void> _pickStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(1950),
      lastDate: _latestStart,
    );
    if (picked != null) {
      setState(() => _start = DateUtils.dateOnly(picked));
    }
  }

  Medication _result(MedicationState state) {
    final now = DateTime.now();
    final existing = _existing;
    if (existing == null) {
      return Medication(
        id: '${now.microsecondsSinceEpoch}',
        name: _name.text.trim(),
        phases: [_draft],
        addedAtMs: now.millisecondsSinceEpoch,
        remind: _remind,
      );
    }
    return existing.edited(
      name: _name.text.trim(),
      remind: _remind,
      start: _start,
      dose: _draft.dose,
      minutes: _minutes,
      effective: state.schedule.changeAppliesFrom(existing, now),
    );
  }

  /// Asks for notifications first: the reminder is what they are wanted for.
  Future<void> _save() async {
    final state = context.read<MedicationState>();
    final medication = _result(state);
    Navigator.of(context).pop();
    if (medication.remind) {
      await Permission.notification.request().catchError(
        (Object _) => PermissionStatus.denied,
      );
    }
    await state.save(medication);
  }

  @override
  Widget build(BuildContext context) {
    return InkSheet(
      titleKey: _existing == null ? 'medication.add' : 'medication.edit',
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 18,
          children: [
            _text('medication.name', _name, 'medication.name_hint'),
            _text('medication.dose', _dose, 'medication.dose_hint'),
            LabeledField(
              labelKey: 'medication.times',
              child: MedicationTimesField(
                phase: _draft,
                onChanged: (minutes) => setState(() => _minutes = minutes),
              ),
            ),
            _options(),
            if (_appliesTomorrow()) _tomorrowNote(),
            FilledButton(
              onPressed: _complete ? _save : null,
              child: const LocaleText('medication.save'),
            ),
            if (_existing case final existing?)
              MedicationEditorFooter(medication: existing),
          ],
        ),
      ),
    );
  }

  Widget _text(String label, TextEditingController controller, String hint) =>
      LabeledField(
        labelKey: label,
        fill: context.ink.ground,
        child: TextField(
          controller: controller,
          autofocus: _existing == null && controller == _name,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: Locales.string(context, hint)),
        ),
      );

  Widget _options() => InkPanel.list(
    color: context.ink.ground,
    rows: [
      ListRow(
        icon: PhosphorIconsBold.calendarBlank,
        title: Locales.string(context, 'medication.start'),
        trailing: Text(
          DateFormat.yMMMd(
            Localizations.localeOf(context).toLanguageTag(),
          ).format(_start),
          style: InkText.row,
        ),
        onTap: _pickStart,
      ),
      ListRow(
        icon: PhosphorIconsBold.bell,
        title: Locales.string(context, 'medication.remind'),
        trailing: Switch(
          value: _remind,
          onChanged: (value) => setState(() => _remind = value),
        ),
        onTap: () => setState(() => _remind = !_remind),
      ),
    ],
  );

  /// Whether the edited dose or times have to wait for tomorrow
  /// (`MedicationSchedule.changeAppliesFrom`).
  bool _appliesTomorrow() {
    final existing = _existing;
    if (existing == null || existing.phases.last.samePlanAs(_draft)) {
      return false;
    }
    final now = DateTime.now();
    return context
        .read<MedicationState>()
        .schedule
        .changeAppliesFrom(existing, now)
        .isAfter(now);
  }

  Widget _tomorrowNote() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: LocaleText(
      'medication.from_tomorrow',
      style: InkText.label.copyWith(color: context.ink.muted, height: 1.4),
    ),
  );
}

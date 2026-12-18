import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_sheet.dart';
import 'package:insulink/src/injection/pre_bolus/routine_labels.dart';
import 'package:insulink/src/injection/pre_bolus/switched_off_routines.dart';
import 'package:insulink/src/profile/profile_toggle_row.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// What a tap on a routine opens: whether it brings a pre-bolus offer, and the
/// way on to its place. Pops with true when the user wants the place.
///
/// The switch is stored at once, so the offer follows it on the service's next
/// tick; the list behind is read again when the sheet closes.
class RoutineSheet extends StatefulWidget {
  const RoutineSheet({
    super.key,
    required this.labels,
    required this.switchedOff,
    required this.placeNamed,
  });

  final RoutineLabels labels;
  final SwitchedOffRoutines switchedOff;

  /// Whether the place already has a name, which the button then edits.
  final bool placeNamed;

  @override
  State<RoutineSheet> createState() => _RoutineSheetState();
}

class _RoutineSheetState extends State<RoutineSheet> {
  late SwitchedOffRoutines _switchedOff = widget.switchedOff;

  bool get _offered => !_switchedOff.isOff(widget.labels.routine);

  Future<void> _offer(bool offered) async {
    final switched = _switchedOff.switched(
      widget.labels.routine,
      off: !offered,
    );
    await switched.save();
    if (mounted) {
      setState(() => _switchedOff = switched);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = widget.labels;
    return InkSheet(
      title: Text(
        '${labels.time}  ${labels.place(context)}',
        style: InkText.bigValue.copyWith(fontSize: 20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProfileToggleRow(
            labelKey: 'profile.pre_bolus.routines.offer',
            value: _offered,
            onChanged: _offer,
          ),
          Text(
            labels.text(context, 'offer_body'),
            style: InkText.label.copyWith(color: context.ink.muted),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(PhosphorIconsBold.mapPin),
            label: Text(
              labels.text(
                context,
                widget.placeNamed ? 'edit_place' : 'name_place',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:insulink/src/injection/pre_bolus/pre_bolus_settings.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview_section.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview_skeleton.dart';
import 'package:insulink/src/profile/notifications/notification_threshold_card.dart';
import 'package:insulink/src/profile/notifications/notification_toggle.dart';

/// The settings page of the meal routines and their pre-bolus offer, with the
/// routines found so far below the settings that shape them.
///
/// The switch turns both off: with it off no routine is looked for and no
/// history is collected for one. Every setting stays visible either way, so the
/// numbers can be set first and the switch turned on after.
class PreBolusSection extends StatefulWidget {
  const PreBolusSection({super.key});

  @override
  State<PreBolusSection> createState() => _PreBolusSectionState();
}

class _PreBolusSectionState extends State<PreBolusSection> {
  RoutineOverview? _overview;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final overview = await RoutineOverview.load(DateTime.now());
    if (mounted) {
      setState(() => _overview = overview);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NotificationToggle(PreBolusSettings.enabled, onApplied: _reload),
        for (final threshold in PreBolusSettings.thresholds) ...[
          const SizedBox(height: 10),
          NotificationThresholdCard(threshold, onSaved: _reload),
        ],
        switch (_overview) {
          final overview? => RoutineOverviewSection(
            overview,
            onChanged: _reload,
          ),
          null => const RoutineOverviewSkeleton(),
        },
      ],
    );
  }
}

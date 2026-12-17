import 'package:flutter/material.dart';
import 'package:insulink/src/injection/pre_bolus/pre_bolus_settings.dart';
import 'package:insulink/src/profile/notifications/notification_threshold_card.dart';
import 'package:insulink/src/profile/notifications/notification_toggle.dart';

/// The settings page of the meal routines and their pre-bolus offer.
///
/// The switch turns both off: with it off no routine is looked for and no
/// history is collected for one. Every setting stays visible either way, so the
/// numbers can be set first and the switch turned on after.
class PreBolusSection extends StatelessWidget {
  const PreBolusSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NotificationToggle(PreBolusSettings.enabled),
        for (final threshold in PreBolusSettings.thresholds) ...[
          const SizedBox(height: 10),
          NotificationThresholdCard(threshold),
        ],
      ],
    );
  }
}

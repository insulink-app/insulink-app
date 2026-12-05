import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/profile/basal/profile_basal_selection.dart';
import 'package:insulink/src/profile/notifications/notification_setting.dart';
import 'package:insulink/src/profile/notifications/notification_toggle.dart';
import 'package:insulink/src/profile/tuning/basal_tuning_card.dart';
import 'package:insulink/src/profile/tuning/factor_tuning_card.dart';

/// Every settings suggestion on one page, checkable any time: the bolus
/// factors per stretch of the day, and the basal profile per hour. The weekly
/// notification opens it with [runOnOpen], which runs the read-only factor
/// check at once; the basal check writes a profile, so it stays a tap.
///
/// The basal profiles are listed above their check because the check answers
/// by adding one to that list.
class SettingsSuggestionsSection extends StatelessWidget {
  const SettingsSuggestionsSection({super.key, this.runOnOpen = false});

  final bool runOnOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _muted(context, 'profile.suggestions.advisory'),
        const SizedBox(height: 8),
        const NotificationToggle(NotificationSetting.settingsSuggestions),
        const SizedBox(height: 24),
        _heading('profile.bolus'),
        FactorTuningCard(runOnOpen: runOnOpen),
        const SizedBox(height: 28),
        _heading('profile.basal'),
        const ProfileBasalSelection(),
        const SizedBox(height: 16),
        const BasalTuningCard(),
      ],
    );
  }

  Widget _heading(String key) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LocaleText(
        key,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _muted(BuildContext context, String key) {
    return LocaleText(
      key,
      style: TextStyle(
        fontSize: 13,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

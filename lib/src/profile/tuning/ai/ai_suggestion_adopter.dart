import 'package:insulink/src/profile/bolus/factor_schedule_setting.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_check.dart';
import 'package:insulink/src/profile/tuning/day_block.dart';

/// Writes a checked AI suggestion into the bolus factors, the way an adopted
/// computed suggestion is written: its stretch of the day is scaled to the
/// proposal, the shape of the schedule kept (`docs/FACTOR_SCHEDULE.md`). Only
/// the two factors, and only with a number [AiSuggestionCheck] let through;
/// basal and target stay with their editors.
class AiSuggestionAdopter {
  const AiSuggestionAdopter(this.bolus);

  final ProfileBolusState bolus;

  bool canAdopt(CheckedAiSuggestion checked) => _target(checked) != null;

  Future<void> adopt(CheckedAiSuggestion checked) async {
    final target = _target(checked);
    if (target == null) {
      return;
    }
    final hours = _hours(checked.suggestion.block);
    switch (checked.suggestion.setting) {
      case 'carb_ratio':
        await bolus.setCarbSchedule(
          FactorScheduleSetting.carb.adopted(
            bolus.carbSchedule,
            target,
            hours: hours,
          ),
        );
      case 'correction_factor':
        await bolus.setCorrectionSchedule(
          FactorScheduleSetting.correction.adopted(
            bolus.correctionSchedule,
            target,
            hours: hours,
          ),
        );
    }
  }

  int? _target(CheckedAiSuggestion checked) {
    final setting = checked.suggestion.setting;
    if (setting != 'carb_ratio' && setting != 'correction_factor') {
      return null;
    }
    final proposed = double.tryParse(
      (checked.proposed ?? '').replaceAll(',', '.'),
    );
    return proposed?.round();
  }

  Iterable<int>? _hours(String? block) {
    for (final period in DayBlock.values) {
      if (period.name == block) {
        return period.hours;
      }
    }
    return null;
  }
}

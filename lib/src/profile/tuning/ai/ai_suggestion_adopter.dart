import 'package:insulink/src/profile/basal/basal_profile.dart';
import 'package:insulink/src/profile/basal/profile_basal_state.dart';
import 'package:insulink/src/profile/bolus/factor_schedule_setting.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_check.dart';
import 'package:insulink/src/profile/tuning/day_block.dart';

/// Writes a checked AI suggestion into the settings, only with a number
/// [AiSuggestionCheck] let through. The bolus factors scale their stretch of
/// the day to the proposal, the shape of the schedule kept
/// (`docs/FACTOR_SCHEDULE.md`); basal scales the active profile's hours of the
/// stretch by the same ratio, on the pod's 0.05 U/h grid; the insulin duration
/// takes the whole hour. The target has no single number and stays with its
/// editor.
class AiSuggestionAdopter {
  const AiSuggestionAdopter({required this.bolus, required this.basal});

  final ProfileBolusState bolus;
  final ProfileBasalState basal;

  static const adoptable = {
    'basal',
    'carb_ratio',
    'correction_factor',
    'insulin_duration',
  };

  bool canAdopt(CheckedAiSuggestion checked) =>
      adoptable.contains(checked.suggestion.setting) &&
      _number(checked.proposed) != null &&
      _number(checked.current) != null;

  Future<void> adopt(CheckedAiSuggestion checked) async {
    final proposed = _number(checked.proposed);
    final current = _number(checked.current);
    if (!canAdopt(checked) || proposed == null || current == null) {
      return;
    }
    final hours = _hours(checked.suggestion.block);
    switch (checked.suggestion.setting) {
      case 'carb_ratio':
        await bolus.setCarbSchedule(
          FactorScheduleSetting.carb.adopted(
            bolus.carbSchedule,
            proposed.round(),
            hours: hours,
          ),
        );
      case 'correction_factor':
        await bolus.setCorrectionSchedule(
          FactorScheduleSetting.correction.adopted(
            bolus.correctionSchedule,
            proposed.round(),
            hours: hours,
          ),
        );
      case 'insulin_duration':
        await bolus.setInsulinDurationH(proposed.round());
      case 'basal':
        _scaleBasal(
          hours ?? List.generate(24, (hour) => hour),
          proposed / current,
        );
    }
  }

  void _scaleBasal(Iterable<int> hours, double ratio) {
    final profile = basal.active.copy();
    for (final hour in hours) {
      final scaled = profile.rates[hour] * ratio;
      final onGrid = (scaled / BasalProfile.step).round() * BasalProfile.step;
      profile.setHour(hour, onGrid.clamp(0, BasalProfile.maxRate).toDouble());
    }
    basal.updateProfile(basal.activeIndex, profile);
  }

  double? _number(String? text) =>
      double.tryParse((text ?? '').replaceAll(',', '.'));

  Iterable<int>? _hours(String? block) {
    for (final period in DayBlock.values) {
      if (period.name == block) {
        return period.hours;
      }
    }
    return null;
  }
}

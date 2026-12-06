import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/profile/bolus/factor_schedule.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_adopter.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_check.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_reply.dart';

import '../support/secure_storage_mock.dart';

/// Adopting an AI suggestion scales only its stretch of the day.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  CheckedAiSuggestion checked(String setting, String? proposed) => (
    suggestion: AiSuggestion(
      setting: setting,
      block: 'morning',
      current: '12',
      proposed: proposed ?? '',
      reason: '',
    ),
    current: '12',
    proposed: proposed,
    noteKey: null,
  );

  ProfileBolusState bolus() => ProfileBolusState(
    correctionSchedule: FactorSchedule.flat(40),
    carbSchedule: FactorSchedule.flat(12),
    maxBolus: 10,
    insulinDurationH: 4,
  );

  test('a carb ratio moves only the morning hours', () async {
    installSecureStorageMock();
    final state = bolus();
    await AiSuggestionAdopter(state).adopt(checked('carb_ratio', '10'));
    expect(state.carbSchedule.values[8], 10);
    expect(state.carbSchedule.values[20], 12);
  });

  test('basal, target and a held back number are not adoptable', () {
    final adopter = AiSuggestionAdopter(bolus());
    expect(adopter.canAdopt(checked('basal', '1')), isFalse);
    expect(adopter.canAdopt(checked('carb_ratio', null)), isFalse);
    expect(adopter.canAdopt(checked('correction_factor', '36')), isTrue);
  });
}

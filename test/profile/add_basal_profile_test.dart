import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/profile/basal/basal_profile.dart';
import 'package:insulink/src/profile/basal/profile_basal_state.dart';

import '../support/secure_storage_mock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(installSecureStorageMock);

  ProfileBasalState stateWith() => ProfileBasalState([
    BasalProfile(
      name: 'Alltag',
      rates: List<double>.filled(24, 1.0),
      peaks: const [],
      dailyTotal: 24,
    ),
  ], 0);

  /// Adding a blank profile selects it: the user asked for a profile to edit.
  test('adding a profile selects it', () {
    final state = stateWith();

    final index = state.addProfile('Wochenende');

    expect(state.activeIndex, index);
  });
}

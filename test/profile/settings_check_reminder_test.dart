import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/profile/tuning/settings_check_reminder.dart';

import '../support/secure_storage_mock.dart';

/// The weekly check runs once a week, and never on the very first tick.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, String> storage;
  final monday = DateTime(2026, 5, 4, 9);

  setUp(() {
    storage = installSecureStorageMock();
  });

  test('the first tick only starts the clock', () async {
    expect(await const SettingsCheckReminder().isDue(monday), isFalse);
    expect(storage[SettingsCheckReminder.stampKey], isNotNull);
  });

  test('due a week after the last check, not before', () async {
    storage[SettingsCheckReminder.stampKey] =
        '${monday.millisecondsSinceEpoch}';
    const reminder = SettingsCheckReminder();
    expect(
      await reminder.isDue(monday.add(const Duration(days: 6, hours: 23))),
      isFalse,
    );
    expect(await reminder.isDue(monday.add(const Duration(days: 7))), isTrue);
  });
}

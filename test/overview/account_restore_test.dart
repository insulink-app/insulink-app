import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/google_health/google_health_handoff.dart';
import 'package:insulink/src/google_health/health_restore_wish.dart';
import 'package:insulink/src/overview/account_restore/account_restore_offers.dart';
import 'package:insulink/src/profile/remote_review/remote_settings_review.dart';

import '../support/secure_storage_mock.dart';

/// One box takes over everything the account holds, from two offers on, and
/// the account remembers Google Health only as a wish.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('settings come first, and one offer alone is no bundle', () {
    const all = AccountRestoreOffers(
      settings: [RemoteSettingsGroup.dosing],
      health: true,
    );

    expect(all.itemKeys, [
      'overview.restore_all.item.settings',
      'overview.restore_all.item.health',
    ]);
    expect(all.isSeveral, isTrue);
    expect(const AccountRestoreOffers(health: true).isSeveral, isFalse);
    expect(const AccountRestoreOffers().itemKeys, isEmpty);
  });

  test('a pulled wish is open and survives the next push', () async {
    final storage = installSecureStorageMock();
    const wish = HealthRestoreWish();

    expect(await wish.isOpen(), isFalse);
    expect(await wish.collected(), isFalse);

    storage[HealthRestoreWish.storageKey] = 'true';

    expect(await wish.isOpen(), isTrue);
    expect(await wish.collected(), isTrue);
  });

  test('connected closes the wish, dismissed ends it', () async {
    final storage = installSecureStorageMock();
    const wish = HealthRestoreWish();
    storage[HealthRestoreWish.storageKey] = 'true';
    storage[GoogleHealthHandoff.connectedKey] = 'true';

    expect(await wish.isOpen(), isFalse);
    expect(await wish.collected(), isTrue);

    storage[GoogleHealthHandoff.connectedKey] = 'false';
    await wish.dismiss();

    expect(await wish.isOpen(), isFalse);
    expect(await wish.collected(), isFalse);
  });
}

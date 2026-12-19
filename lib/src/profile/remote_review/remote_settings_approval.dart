import 'package:flutter/material.dart';
import 'package:insulink/src/injection/biometric_auth.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/remote_review/remote_settings_review.dart';

/// Takes over the held account settings once the user has confirmed with the
/// fingerprint or the device PIN, where the phone has one. The guard switches
/// are not asked: they are among the held settings themselves.
class RemoteSettingsApproval {
  const RemoteSettingsApproval([this._review = const RemoteSettingsReview()]);

  final RemoteSettingsReview _review;

  /// Whether the settings were applied. False when the user did not confirm.
  Future<bool> apply(BuildContext context) async {
    final reason = Locales.string(context, 'settings_review.reason');
    final auth = BiometricAuth();
    final confirmed =
        !await auth.canAuthenticate() ||
        await auth.confirm(reason, allowDeviceCredential: true);
    if (confirmed) {
      await _review.apply();
    }
    return confirmed;
  }
}

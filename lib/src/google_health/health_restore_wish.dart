import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:insulink/src/google_health/google_health_handoff.dart';

/// Whether the account remembers Google Health (and with it the Fitbit) as
/// connected, so a reinstalled app can offer to connect it again.
///
/// The connection itself cannot come from the account: Health Connect hands
/// its permissions to one install and takes them back with it. So the account
/// carries only the wish, under a key of its own, and the phone turns it into
/// a connection once the user grants access again. The band needs nothing: it
/// is bonded to the phone, not to the app.
class HealthRestoreWish {
  const HealthRestoreWish();

  /// A settings key ([ProfileSettings.collect]), so the account pull writes it.
  static const storageKey = 'google_health_connected';
  static const _storage = FlutterSecureStorage();

  /// What goes to the account: connected here, or still wished for. Without
  /// the second half the first push of a reinstalled app would erase the wish
  /// it has just pulled.
  Future<bool> collected() async =>
      await const GoogleHealthHandoff().connected() || await _wished();

  /// Whether there is a connection to offer: wished for and not there yet.
  Future<bool> isOpen() async =>
      await _wished() && !await const GoogleHealthHandoff().connected();

  /// The user does not want it here, or disconnected it.
  Future<void> dismiss() => _storage.write(key: storageKey, value: 'false');

  Future<bool> _wished() async =>
      await _storage.read(key: storageKey) == 'true';
}

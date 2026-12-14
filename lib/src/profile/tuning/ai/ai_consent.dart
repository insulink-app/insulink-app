import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Whether the user accepted, on this phone, that the AI features (settings
/// review and data chat) send their data through their Insulink server to
/// Anthropic. Accepted once with a button and then kept; deliberately not
/// synced: consent is given where the button is pressed.
class AiConsent {
  const AiConsent([this._storage = const FlutterSecureStorage()]);

  static const storageKey = 'ai_suggestions_consent';

  final FlutterSecureStorage _storage;

  Future<bool> load() async => await _storage.read(key: storageKey) == 'true';

  Future<void> accept() => _storage.write(key: storageKey, value: 'true');
}

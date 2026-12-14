import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Whether the user agreed, on this phone, that an AI feature sends their data
/// through their Insulink server to Anthropic: the settings review under
/// [storageKey], the data chat under [chatStorageKey], since the chat sends far
/// more. Off until confirmed, and deliberately not synced: consent is given
/// where the button is pressed.
class AiConsent {
  const AiConsent([
    this._storage = const FlutterSecureStorage(),
    this._key = storageKey,
  ]);

  const AiConsent.chat([this._storage = const FlutterSecureStorage()])
    : _key = chatStorageKey;

  static const storageKey = 'ai_suggestions_consent';
  static const chatStorageKey = 'ai_chat_consent';

  final FlutterSecureStorage _storage;
  final String _key;

  Future<bool> load() async => await _storage.read(key: _key) == 'true';

  Future<void> save(bool granted) =>
      _storage.write(key: _key, value: '$granted');
}

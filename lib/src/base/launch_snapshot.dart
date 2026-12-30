import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';

/// The storage platform `LaunchStorage` installs for a cold start: it reads
/// [platform] once and answers every `read`, `readAll` and `containsKey` from
/// that one map. Writes go through to [platform] and into the map.
///
/// Only calls with the options of the first call are served, which is
/// `LaunchStorage.begin`'s own and so the defaults every call site uses. Other
/// options may name another store, so those calls pass through untouched.
///
/// A call is bound to the snapshot at the moment it is issued, so one issued
/// just before the launch ends is still answered from it.
class LaunchSnapshot extends FlutterSecureStoragePlatform {
  LaunchSnapshot(this.platform);

  /// The platform this one stands in front of, restored when the launch ends.
  final FlutterSecureStoragePlatform platform;

  Map<String, String>? _options;

  /// Completes with null when [platform] could not be read. Every call then
  /// asks the platform itself, so a caller gets the real error.
  Future<Map<String, String>?>? _entries;

  /// The snapshot for a call with [options], started by the first call. Null
  /// inside means the call has to go to [platform].
  Future<Map<String, String>?> _entriesFor(Map<String, String> options) {
    _options ??= options;
    if (!mapEquals(options, _options)) {
      return Future.value();
    }
    return _entries ??= platform
        .readAll(options: options)
        .then<Map<String, String>?>(Map.of, onError: (Object _) => null);
  }

  Future<Answer> _answer<Answer>(
    Map<String, String> options,
    Answer Function(Map<String, String> entries) fromSnapshot,
    Future<Answer> Function() fromPlatform,
  ) async {
    final entries = await _entriesFor(options);
    if (entries == null) {
      return fromPlatform();
    }
    return fromSnapshot(entries);
  }

  /// Keeps the snapshot in step with a write of this isolate. The change is
  /// queued behind the snapshot when the write is issued, so a read issued
  /// after it sees it and one issued before it does not, the order the
  /// platform's single worker thread gives them.
  ///
  /// ponytail: the change is not taken back when the platform rejects the
  /// write. The snapshot then holds a value the store does not, until the
  /// launch ends a few frames later.
  void _apply(
    Map<String, String> options,
    void Function(Map<String, String> entries) change,
  ) {
    if (!mapEquals(options, _options)) {
      return;
    }
    _entries = _entries?.then((entries) {
      if (entries != null) {
        change(entries);
      }
      return entries;
    });
  }

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) => _answer(
    options,
    (entries) => entries[key],
    () => platform.read(key: key, options: options),
  );

  @override
  Future<bool> containsKey({
    required String key,
    required Map<String, String> options,
  }) => _answer(
    options,
    (entries) => entries.containsKey(key),
    () => platform.containsKey(key: key, options: options),
  );

  /// A copy, so a caller that changes its map does not change the snapshot.
  @override
  Future<Map<String, String>> readAll({required Map<String, String> options}) =>
      _answer(options, Map.of, () => platform.readAll(options: options));

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) {
    _apply(options, (entries) => entries[key] = value);
    return platform.write(key: key, value: value, options: options);
  }

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) {
    _apply(options, (entries) => entries.remove(key));
    return platform.delete(key: key, options: options);
  }

  @override
  Future<void> deleteAll({required Map<String, String> options}) {
    _apply(options, (entries) => entries.clear());
    return platform.deleteAll(options: options);
  }

  @override
  Future<SecureStorageUpgradeStatus> checkUpgradeStatus({
    required Map<String, String> options,
  }) => platform.checkUpgradeStatus(options: options);
}

import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/auth/biometric_lock.dart';
import 'package:insulink/src/base/launch_storage.dart';

/// An in-memory platform that notes every call it gets, so a test can tell a
/// read answered from the launch snapshot from one that reached the platform.
class _CountingPlatform extends FlutterSecureStoragePlatform {
  final Map<String, String> entries = {'language': 'de', 'theme': 'dark'};
  final List<String> calls = [];
  bool failsReadAll = false;

  int count(String method) => calls.where((call) => call == method).length;

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async {
    calls.add('read');
    return entries[key];
  }

  @override
  Future<bool> containsKey({
    required String key,
    required Map<String, String> options,
  }) async {
    calls.add('containsKey');
    return entries.containsKey(key);
  }

  @override
  Future<Map<String, String>> readAll({
    required Map<String, String> options,
  }) async {
    calls.add('readAll');
    if (failsReadAll) {
      throw StateError('keystore unavailable');
    }
    return Map.of(entries);
  }

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) async {
    calls.add('write');
    entries[key] = value;
  }

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async {
    calls.add('delete');
    entries.remove(key);
  }

  @override
  Future<void> deleteAll({required Map<String, String> options}) async {
    calls.add('deleteAll');
    entries.clear();
  }
}

/// Stands in for the first page's `CgmController`: it reads the whole store
/// the moment it is built.
class _StoreReader extends StatefulWidget {
  const _StoreReader();

  @override
  State<_StoreReader> createState() => _StoreReaderState();
}

class _StoreReaderState extends State<_StoreReader> {
  @override
  void initState() {
    super.initState();
    const FlutterSecureStorage().readAll();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  const storage = FlutterSecureStorage();
  const launch = LaunchStorage();
  late FlutterSecureStoragePlatform original;
  late _CountingPlatform platform;

  setUp(() {
    original = FlutterSecureStoragePlatform.instance;
    platform = _CountingPlatform();
    FlutterSecureStoragePlatform.instance = platform;
  });

  tearDown(() {
    launch.end();
    FlutterSecureStoragePlatform.instance = original;
  });

  test('one platform read serves every read of the launch', () async {
    launch.begin();
    expect(await storage.read(key: 'language'), 'de');
    expect(await storage.read(key: 'missing'), isNull);
    expect(await storage.containsKey(key: 'theme'), isTrue);
    expect(await storage.readAll(), platform.entries);
    expect(await storage.readAll(), platform.entries);
    expect(platform.calls, ['readAll']);
  });

  test('a write and a delete show in a later launch read', () async {
    launch.begin();
    await storage.write(key: 'language', value: 'en');
    await storage.delete(key: 'theme');
    expect(await storage.read(key: 'language'), 'en');
    expect(await storage.containsKey(key: 'theme'), isFalse);
    expect(await storage.readAll(), {'language': 'en'});
    expect(platform.entries, {'language': 'en'});
    expect(platform.calls, ['readAll', 'write', 'delete']);
  });

  test('a read issued after an unawaited write sees it', () async {
    launch.begin();
    final written = storage.write(key: 'language', value: 'en');
    expect(await storage.read(key: 'language'), 'en');
    await written;
  });

  test('a caller that changes its map leaves the snapshot alone', () async {
    launch.begin();
    (await storage.readAll()).clear();
    expect(await storage.read(key: 'language'), 'de');
  });

  test('after the end reads reach the platform again', () async {
    launch.begin();
    await storage.read(key: 'language');
    launch.end();
    launch.end();
    expect(FlutterSecureStoragePlatform.instance, same(platform));
    await storage.read(key: 'language');
    await storage.readAll();
    expect(platform.calls, ['readAll', 'read', 'readAll']);
  });

  test('a read issued just before the end keeps the snapshot', () async {
    launch.begin();
    final issued = storage.readAll();
    launch.end();
    expect(await issued, platform.entries);
    expect(platform.calls, ['readAll']);
  });

  test('an end without a begin does nothing', () async {
    launch.end();
    expect(FlutterSecureStoragePlatform.instance, same(platform));
    await storage.read(key: 'language');
    expect(platform.calls, ['read']);
  });

  test('other options pass through to the platform', () async {
    launch.begin();
    const other = AndroidOptions(storageNamespace: 'other');
    await storage.read(key: 'language', aOptions: other);
    await storage.write(key: 'language', value: 'en', aOptions: other);
    expect(await storage.read(key: 'language'), 'de');
    expect(platform.calls, ['readAll', 'read', 'write']);
  });

  test('a platform that cannot be read is asked call by call', () async {
    platform.failsReadAll = true;
    launch.begin();
    expect(await storage.read(key: 'language'), 'de');
    await expectLater(storage.readAll(), throwsStateError);
    expect(platform.count('read'), 1);
  });

  test('a message from the service ends the launch', () async {
    launch.begin();
    await storage.read(key: 'language');
    for (final callback in FlutterForegroundTask.dataCallbacks.toList()) {
      callback({'t': 'meals'});
    }
    expect(FlutterForegroundTask.dataCallbacks, isEmpty);
    await storage.read(key: 'language');
    expect(platform.calls, ['readAll', 'read']);
  });

  test('a log line or a pulse from the service does not end it', () async {
    launch.begin();
    await storage.read(key: 'language');
    for (final callback in FlutterForegroundTask.dataCallbacks.toList()) {
      callback({'t': 'log', 'line': 'scanning'});
      callback({'t': 'hr', 'v': 61});
    }
    await storage.read(key: 'language');
    expect(platform.calls, ['readAll']);
  });

  testWidgets('a launch that never reaches its page still ends', (
    tester,
  ) async {
    launch.begin();
    await storage.read(key: 'language');
    await tester.pump(LaunchStorage.lifetime);
    await storage.read(key: 'language');
    expect(platform.calls, ['readAll', 'read']);
  });

  testWidgets('the page behind the app lock still reads the snapshot', (
    tester,
  ) async {
    launch.begin();
    await storage.read(key: 'language');
    launch.endAfterFirstPage();
    await tester.pumpWidget(
      const MaterialApp(home: BiometricLock(child: _StoreReader())),
    );
    await tester.pump();
    expect(find.byType(_StoreReader), findsOneWidget);
    expect(platform.calls, ['readAll']);
    await storage.read(key: 'language');
    expect(platform.calls, ['readAll', 'read']);
  });
}

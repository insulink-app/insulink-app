import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:insulink/src/base/launch_snapshot.dart';

/// Reads the secure storage ONCE for a cold start. Between [begin] and [end]
/// every read of this isolate is answered from one `readAll()`
/// ([LaunchSnapshot]) instead of asking the platform again: the launch loaders
/// read the whole store several times and single keys dozens of times, the
/// store holds the whole glucose archive, and the Android plugin decrypts on
/// one worker thread (`docs/PERFORMANCE.md`).
///
/// Launch-only on purpose. The foreground-service isolate writes into the same
/// store, and the UI isolate has to see those writes through its reloads
/// (`CgmStore.reload`, `MealState.reload`, the pod store). A cache that
/// outlived the launch would hide them. So the launch also ends with the first
/// message from the service that can announce a write ([_chatter] is the rest),
/// and after [lifetime] at the latest.
///
/// [end] is safe to call any number of times, and without a [begin].
class LaunchStorage {
  const LaunchStorage();

  /// The longest a snapshot is served. [endAfterFirstPage] needs frames, and
  /// an app sent to the background during its launch draws none until it is
  /// back, when its reloads have to reach the platform.
  ///
  /// ponytail: a fixed bound, not tied to the app's lifecycle. An app put away
  /// during its launch and brought back inside these seconds still answers
  /// its resume reloads from the snapshot.
  static const Duration lifetime = Duration(seconds: 10);

  /// The service's messages that never announce a write to the store: its log
  /// lines and the live pulse. With a band streaming they arrive every second,
  /// so ending on them would end every launch before its loaders are through.
  static const Set<String> _chatter = {'log', 'hr'};

  static LaunchSnapshot? _snapshot;
  static Timer? _expiry;

  /// Installs the snapshot and starts its one platform read, with the options
  /// every `const FlutterSecureStorage()` call site passes.
  void begin() {
    if (_snapshot != null) {
      return;
    }
    final snapshot = LaunchSnapshot(FlutterSecureStoragePlatform.instance);
    _snapshot = snapshot;
    FlutterSecureStoragePlatform.instance = snapshot;
    const FlutterSecureStorage().readAll().ignore();
    FlutterForegroundTask.addTaskDataCallback(_endOnServiceMessage);
    _expiry = Timer(lifetime, end);
  }

  /// Drops the snapshot and hands the storage back to the platform. A read
  /// that was already issued keeps the snapshot it was issued against.
  void end() {
    final snapshot = _snapshot;
    if (snapshot == null) {
      return;
    }
    _snapshot = null;
    _expiry?.cancel();
    FlutterForegroundTask.removeTaskDataCallback(_endOnServiceMessage);
    if (identical(FlutterSecureStoragePlatform.instance, snapshot)) {
      FlutterSecureStoragePlatform.instance = snapshot.platform;
    }
  }

  /// Ends the launch two frames from now, so the first page still loads from
  /// the snapshot. The first frame builds the page `AuthGate` chose. For a
  /// signed-in user that is `BiometricLock`, which asks the storage whether it
  /// locks and builds `AppPage` one frame later, and with it the
  /// `CgmController` whose `CgmStore.open()` reads the whole store.
  void endAfterFirstPage() {
    if (_snapshot == null) {
      return;
    }
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      binding.addPostFrameCallback((_) => end());
      binding.scheduleFrame();
    });
    binding.scheduleFrame();
  }

  void _endOnServiceMessage(Object message) {
    if (message is Map && _chatter.contains(message['t'])) {
      return;
    }
    end();
  }
}

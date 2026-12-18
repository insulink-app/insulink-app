import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:insulink/src/google_health/google_health_importer.dart';

/// Something the backfill reads one window of history into.
abstract interface class HealthHistorySource {
  /// Reads `[start, end]` from Health Connect and folds it in. Returns how
  /// many entries the window held; throws when a read failed and should be
  /// tried again later.
  Future<int> backfill(DateTime start, DateTime end);
}

/// Reads the Health Connect history older than the regular imports once, so
/// every detail page reaches back as far as Health Connect does, not one month.
///
/// The regular imports read a short window every 15 minutes at most. This
/// walks backwards from where they stop, one [window] at a time with a
/// pause between, and stops after [_emptyToStop] windows in a row held
/// nothing. The cursor is stored after each window, so a pass cut short (the
/// app left the screen, the rate limit) resumes there on the next refresh,
/// and a finished walk is never repeated. It only runs with the "read past
/// data" grant: without it Health Connect hides everything older than 30 days
/// before the first grant, and the walk would end early for good.
/// Details: docs/HEALTH_HISTORY.md.
class HealthHistoryBackfill {
  /// [pause] spaces the windows: a test passes zero.
  HealthHistoryBackfill(
    this._sources, {
    GoogleHealthImporter? importer,
    this._pause = const Duration(seconds: 1),
  }) : _importer = importer ?? GoogleHealthImporter();

  static const window = Duration(days: 30);
  static const _emptyToStop = 6;
  static const _cursorKey = 'google_health.backfill_before';
  static const _doneKey = 'google_health.backfill_done';
  static const _storage = FlutterSecureStorage();
  static final _floor = DateTime(2000);
  static bool _running = false;

  final List<HealthHistorySource> _sources;
  final GoogleHealthImporter _importer;
  final Duration _pause;

  /// One pass, when one is due. Never throws: a failed window is read again
  /// on the next pass.
  Future<void> run() async {
    if (_running || await _storage.read(key: _doneKey) == 'true') {
      return;
    }
    _running = true;
    try {
      await _walkIfAllowed();
    } catch (error) {
      debugPrint('[gh-backfill] stopped: $error');
    } finally {
      _running = false;
    }
  }

  Future<void> _walkIfAllowed() async {
    if (await _importer.historyReadsMissing()) {
      return;
    }
    await _walk();
  }

  /// Windows backwards from the cursor until the history runs dry.
  Future<void> _walk() async {
    var before = await _cursor();
    var emptyInARow = 0;
    while (emptyInARow < _emptyToStop && before.isAfter(_floor)) {
      if (!_onScreen) {
        return;
      }
      final start = before.subtract(window);
      emptyInARow = await _read(start, before) == 0 ? emptyInARow + 1 : 0;
      before = start;
      await _storage.write(
        key: _cursorKey,
        value: '${start.millisecondsSinceEpoch}',
      );
      await Future<void>.delayed(_pause);
    }
    await _storage.write(key: _doneKey, value: 'true');
  }

  Future<int> _read(DateTime start, DateTime end) async {
    var found = 0;
    for (final source in _sources) {
      found += await source.backfill(start, end);
    }
    return found;
  }

  /// Where the last pass stopped, or where the regular import's window starts.
  Future<DateTime> _cursor() async {
    final stored = int.tryParse(await _storage.read(key: _cursorKey) ?? '');
    if (stored != null) {
      return DateTime.fromMillisecondsSinceEpoch(stored);
    }
    return DateTime.now().subtract(GoogleHealthImporter.recentWindow);
  }

  /// Health Connect refuses reads from an app off screen without the
  /// background grant, and an empty answer would count as history run dry.
  bool get _onScreen {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }
}

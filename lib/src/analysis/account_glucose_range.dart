import 'dart:collection';
import 'dart:convert';
import 'dart:isolate';

import 'package:insulink/src/cgm/cgm_store.dart';
import 'package:insulink/src/request/request.dart';

/// The account's glucose for an analysis window older than the phone keeps.
///
/// The phone's archive holds [CgmStore.archiveRetention]; the account holds all
/// of it. A custom window that starts before the phone's oldest day is read
/// from `/glucose/history/` with its bounds once, kept in memory for as long
/// as that window stays selected, and never written to the archive, which
/// would only prune it again.
class AccountGlucoseRange {
  String? _wanted;
  String? _loaded;
  SplayTreeMap<int, int> _readings = SplayTreeMap<int, int>();
  SplayTreeMap<int, int> _merged = SplayTreeMap<int, int>();
  String? _mergedStamp;

  /// Long enough for the whole history from an api without the range bounds.
  static const Duration _patience = Duration(seconds: 90);

  /// Whether [from] lies before the span the phone keeps.
  bool reachesPastPhone(DateTime from, {DateTime? now}) => from.isBefore(
    (now ?? DateTime.now()).subtract(CgmStore.archiveRetention),
  );

  /// [phone], the phone's archive over the selected window, with the
  /// account's readings of that window beneath it: the phone wins a minute
  /// both hold. Just [phone] until [load] has read the window. Called from
  /// build, so the merge is kept until the phone's side changes.
  SplayTreeMap<int, int> mergedWith(SplayTreeMap<int, int> phone) {
    if (_readings.isEmpty) {
      return phone;
    }
    final phoneStamp =
        '${phone.length}@${phone.isEmpty ? null : phone.lastKey()}';
    if (phoneStamp != _mergedStamp) {
      _merged = SplayTreeMap<int, int>.of(_readings)..addAll(phone);
      _mergedStamp = phoneStamp;
    }
    return _merged;
  }

  /// Forgets the account's readings when a window inside the phone's span is
  /// selected, so they cannot leak into it.
  void clear() {
    _wanted = null;
    _loaded = null;
    _readings = SplayTreeMap<int, int>();
    _mergedStamp = null;
  }

  /// Reads `[from, to]` from the account unless it is already held, and
  /// forgets the last window when this one lies within the phone's span. True
  /// once new readings arrived; false for an unreachable account, which leaves
  /// the window to the phone's archive, and for a window picked over while it
  /// was on its way.
  Future<bool> load(DateTime from, DateTime to) async {
    final window =
        '${from.millisecondsSinceEpoch}-${to.millisecondsSinceEpoch}';
    if (!reachesPastPhone(from)) {
      clear();
      return false;
    }
    if (window == _loaded || window == _wanted) {
      return false;
    }
    clear();
    _wanted = window;
    final readings = await _fetch(from, to);
    if (window != _wanted) {
      return false;
    }
    _wanted = null;
    if (readings == null) {
      return false;
    }
    _adopt(window, readings);
    return true;
  }

  void _adopt(String window, SplayTreeMap<int, int> readings) {
    _loaded = window;
    _readings = readings;
    _mergedStamp = null;
  }

  Future<SplayTreeMap<int, int>?> _fetch(DateTime from, DateTime to) async {
    final fromMs = from.millisecondsSinceEpoch;
    final toMs = to.millisecondsSinceEpoch;
    try {
      final response = await Request.get(
        url: '/glucose/history/?from=$fromMs&to=$toMs',
        timeout: _patience,
      ).send(null);
      if (response?.statusCode != 200) {
        return null;
      }
      final body = response!.body;
      return await Isolate.run(
        () => AccountGlucoseReply(body).readings(fromMs, toMs),
      );
    } catch (_) {
      return null;
    }
  }
}

/// One `/glucose/history/` reply, parsed off the UI thread: a year of readings
/// is megabytes of JSON.
class AccountGlucoseReply {
  const AccountGlucoseReply(this.body);

  final String body;

  /// The readings within `[fromMs, toMs]` by epoch minute, or null for a reply
  /// that is no success. An api without the range bounds answers with the
  /// whole history, so the bounds are applied here too.
  SplayTreeMap<int, int>? readings(int fromMs, int toMs) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic> || decoded['success'] != true) {
      return null;
    }
    final readings = SplayTreeMap<int, int>();
    for (final entry in decoded['entries'] as List<dynamic>) {
      final time = (entry['time'] as num).toInt();
      if (time >= fromMs && time <= toMs) {
        readings[time ~/ Duration.millisecondsPerMinute] =
            (entry['value'] as num).round();
      }
    }
    return readings;
  }
}

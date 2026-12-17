import 'dart:convert';
import 'dart:isolate';

import '../request/request.dart';
import '../sport/sport_store.dart';
import '../sport/training/cardio_models.dart';
import 'place_history.dart';

/// Reads the [PlaceHistory] together: what is stored, the fixes the location
/// log holds by now, and once, after an install, the account's older ones.
///
/// Reads only. The service isolate is the one writer (`RoutineSource`), so two
/// isolates can never lose one another's days.
class PlaceHistorySource {
  const PlaceHistorySource();

  /// The account's fixes are megabytes, so one isolate asks for them once, and
  /// after a failure not again for [_retryAfter].
  static PlaceHistory? _account;
  static DateTime? _askedAt;
  static const Duration _retryAfter = Duration(hours: 6);

  /// The log of half a year takes the server a while to write out.
  static const Duration _patience = Duration(seconds: 90);

  Future<PlaceHistory> read(DateTime now) async {
    const store = PlaceHistoryStore();
    final log = await const SportStore().loadLocationLog();
    final known = (await store.load()).extendedWith(log, now: now);
    if (await store.isBackfilled()) {
      return known;
    }
    final account = await _accountHistory(now);
    return account == null ? known : known.precededBy(account);
  }

  /// Whether [read] has the account's part by now.
  bool get hasAccount => _account != null;

  Future<PlaceHistory?> _accountHistory(DateTime now) async {
    final askedAt = _askedAt;
    final isWaiting =
        askedAt != null && now.difference(askedAt).abs() < _retryAfter;
    if (_account != null || isWaiting) {
      return _account;
    }
    _askedAt = now;
    final response = await Request.get(
      url: '/location/find/',
      timeout: _patience,
    ).send(null);
    if (response?.statusCode != 200) {
      return null;
    }
    final body = response!.body;
    return _account = await Isolate.run(() => parseAccountLog(body, now));
  }
}

/// The account's location log as a history, or null when [body] is no log.
/// Top level and pure, so it can run in an isolate of its own.
PlaceHistory? parseAccountLog(String body, DateTime now) {
  try {
    final json = jsonDecode(body) as Map<String, dynamic>;
    final fixes = (json['locations'] as List).cast<Map<String, dynamic>>();
    return const PlaceHistory([]).extendedWith([
      for (final fix in fixes)
        TrackPoint(
          lat: (fix['lat'] as num).toDouble(),
          lng: (fix['lng'] as num).toDouble(),
          tMs: fix['time'] as int,
        ),
    ], now: now);
  } on Object {
    return null;
  }
}

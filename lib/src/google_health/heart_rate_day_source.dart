import 'package:flutter/foundation.dart';
import 'package:insulink/src/google_health/google_health_importer.dart';
import 'package:insulink/src/google_health/intraday_pulse_store.dart';
import 'package:insulink/src/google_health/pulse_sync.dart';

/// Where the pulse page gets the curve of a window from, so any past day can
/// be shown, not only the days the phone keeps.
///
/// Health Connect is read first and what it holds goes into the local store
/// (and the account). The store is the answer whenever it covers the window.
/// A day older than the store keeps ([IntradayPulseStore.keepsFrom]) comes
/// from Health Connect directly, and failing that from the account
/// (docs/HEALTH_HISTORY.md).
class HeartRateDaySource {
  const HeartRateDaySource();

  static const _store = IntradayPulseStore();

  /// The ascending curve of `[from, to]`, one point per minute.
  Future<List<PulseSample>> curve(DateTime from, DateTime to) async {
    final fresh = await _fromHealthConnect(from, to);
    final stored = await _store.rangeCurve(from, to);
    if (stored.isNotEmpty) {
      return stored;
    }
    if (fresh.isNotEmpty) {
      return _perMinute(fresh);
    }
    if (from.isBefore(_store.keepsFrom)) {
      return PulseSync().fetchBetween(from, to);
    }
    return const [];
  }

  /// Health Connect's samples, stored and synced; none when the read fails.
  Future<List<PulseSample>> _fromHealthConnect(
    DateTime from,
    DateTime to,
  ) async {
    try {
      final fresh = await GoogleHealthImporter().heartRateBetween(from, to);
      PulseSync().push(await _store.merge(fresh));
      return fresh;
    } catch (error) {
      debugPrint('intraday-hr: source failed: $error');
      return const [];
    }
  }

  /// [samples] averaged to one point per minute, as the store holds them.
  List<PulseSample> _perMinute(List<PulseSample> samples) {
    final buckets = _store.bucketByMinute(samples);
    final minutes = buckets.keys.toList()..sort();
    return [
      for (final minute in minutes)
        (
          at: DateTime.fromMillisecondsSinceEpoch(minute * 60000),
          bpm: buckets[minute]!,
        ),
    ];
  }
}

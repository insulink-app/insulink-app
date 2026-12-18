import 'package:health/health.dart';

import '../sport_models.dart';
import '../sport_state.dart';
import 'sport_activity_state.dart';

/// Outcome of a Health import.
enum HealthImportResult { success, unavailable, denied }

/// Imports the last [_historyDays] of data from Google Health (Health Connect):
/// steps, distance and calories are merged day-by-day into the persistent
/// activity archive (the basis of the detail pages), today additionally feeds the
/// "Today" tiles, and weight entries flow into the history. Wraps the `health`
/// plugin (Android/Health Connect), mirroring [GoogleHealthImporter].
///
/// Steps/distance/calories are read via Health Connect's AGGREGATION API (daily
/// buckets) rather than raw records: it de-duplicates across source apps and is
/// far less likely to hit read rate-limits than summing thousands of raw points.
class HealthImporter {
  final Health _health = Health();

  /// How far back the regular import reads. Older days come in once through
  /// [importHistory] (`HealthHistoryBackfill`, docs/HEALTH_HISTORY.md).
  static const _historyDays = 90;

  /// Today and the six days before it are read per source (see
  /// [_withBusiestSources]): covers a day the band synced after the app was
  /// last open, and repairs a week of days the aggregate already lowered.
  static const _perSourceDays = 7;

  /// One day, in seconds, the aggregation bucket size.
  static const _dayInterval = 86400;

  /// Public so [HealthPermissions] can request these together with the Google
  /// Health metrics — one prompt instead of two disjoint ones.
  static const types = [
    HealthDataType.STEPS,
    HealthDataType.DISTANCE_DELTA,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.WEIGHT,
  ];
  static final _read = List.filled(types.length, HealthDataAccess.READ);

  /// Reads what has ALREADY been granted — never prompts, so opening the Sport
  /// page (which imports on open) cannot pop a dialog. Asking is
  /// [HealthPermissions]' job, from the connect button or the manual import.
  Future<HealthImportResult> import(
    SportState sport,
    SportActivityState activity,
  ) async {
    await _health.configure();
    if (await _health.getHealthConnectSdkStatus() !=
        HealthConnectSdkStatus.sdkAvailable) {
      return HealthImportResult.unavailable;
    }
    if (await _health.hasPermissions(types, permissions: _read) != true) {
      return HealthImportResult.denied;
    }
    final now = DateTime.now();
    final start = now.subtract(const Duration(days: _historyDays));
    final archive = await _withBusiestSources(
      await _dailyArchive(start, now),
      now,
    );
    await activity.mergeArchive(archive);
    _applyToday(activity, archive, now);
    await sport.mergeWeights(await _weights(start, now));
    return HealthImportResult.success;
  }

  /// One window of the history backfill: the daily totals and weights of
  /// `[start, end]` merged into the archives, without touching today's tiles.
  /// Returns how many days and weights Health Connect held there.
  Future<int> importHistory(
    DateTime start,
    DateTime end,
    SportState sport,
    SportActivityState activity,
  ) async {
    final archive = await _dailyArchive(start, end);
    final weights = await _weights(start, end);
    if (archive.isNotEmpty) {
      await activity.mergeArchive(archive);
    }
    await sport.mergeWeights(weights);
    return archive.length + weights.length;
  }

  /// Also apply today to the "Today" tiles (overrides the pedometer estimate).
  void _applyToday(
    SportActivityState activity,
    List<DailyActivity> archive,
    DateTime now,
  ) {
    final today = _dateKey(now);
    for (final day in archive) {
      if (day.dateKey == today) {
        activity.setImported(
          steps: day.steps,
          distanceKm: day.distanceKm,
          calories: day.calories,
        );
        return;
      }
    }
  }

  /// [archive] with the last [_perSourceDays] raised to the steps of the one
  /// app that counted the most (the band, when it was worn). The aggregation
  /// keeps only the source Health Connect ranks first, and with the phone ranked
  /// above Google Health a 30000 step day was stored as the phone's 10000 once
  /// it was no longer today. Summing all sources instead would count every step
  /// twice. Older days keep the aggregate: raw reads cost Health Connect quota.
  Future<List<DailyActivity>> _withBusiestSources(
    List<DailyActivity> archive,
    DateTime now,
  ) async {
    final byDate = {for (final day in archive) day.dateKey: day};
    for (var daysBack = 0; daysBack < _perSourceDays; daysBack++) {
      final dayStart = DateTime(now.year, now.month, now.day - daysBack);
      final dayEnd = daysBack == 0
          ? now
          : DateTime(now.year, now.month, now.day - daysBack + 1);
      final busiest = await _busiestSourceSteps(dayStart, dayEnd);
      final key = _dateKey(dayStart);
      byDate[key] = (byDate[key] ?? _emptyDay(key)).withAtLeastSteps(busiest);
    }
    return byDate.values.toList();
  }

  DailyActivity _emptyDay(String key) =>
      DailyActivity(dateKey: key, steps: 0, distanceKm: 0, calories: 0);

  /// The steps of the one app that counted the most between [start] and [end].
  Future<int> _busiestSourceSteps(DateTime start, DateTime end) async {
    try {
      final points = await _health.getHealthDataFromTypes(
        types: [HealthDataType.STEPS],
        startTime: start,
        endTime: end,
      );
      final perSource = <String, num>{};
      for (final point in _health.removeDuplicates(points)) {
        if (point.value case final NumericHealthValue value) {
          perSource[point.sourceId] =
              (perSource[point.sourceId] ?? 0) + value.numericValue;
        }
      }
      return perSource.values
          .fold<num>(0, (max, steps) => steps > max ? steps : max)
          .round();
    } catch (_) {
      return 0;
    }
  }

  Future<List<DailyActivity>> _dailyArchive(
    DateTime start,
    DateTime end,
  ) async {
    final steps = await _dailyTotals(HealthDataType.STEPS, start, end);
    final distance = await _dailyTotals(
      HealthDataType.DISTANCE_DELTA,
      start,
      end,
    );
    final calories = await _dailyTotals(
      HealthDataType.ACTIVE_ENERGY_BURNED,
      start,
      end,
    );
    final keys = {...steps.keys, ...distance.keys, ...calories.keys};
    return [
      for (final key in keys)
        DailyActivity(
          dateKey: key,
          steps: (steps[key] ?? 0).round(),
          distanceKm: (distance[key] ?? 0) / 1000,
          calories: calories[key] ?? 0,
        ),
    ];
  }

  /// Daily totals of an aggregatable type across the range, via Health Connect's
  /// aggregation (one bucket per day). Distance comes back in metres, energy in
  /// kilocalories.
  Future<Map<String, double>> _dailyTotals(
    HealthDataType type,
    DateTime start,
    DateTime end,
  ) async {
    final out = <String, double>{};
    try {
      final points = await _health.getHealthIntervalDataFromTypes(
        startDate: start,
        endDate: end,
        types: [type],
        interval: _dayInterval,
      );
      for (final point in points) {
        final value = point.value;
        if (value is NumericHealthValue) {
          final total = value.numericValue.toDouble();
          // Aggregation emits a bucket for EVERY day, including empty ones
          // (value 0). Skip those, so the archive never fills with zero-days.
          if (total <= 0) {
            continue;
          }
          final key = _dateKey(point.dateFrom.toLocal());
          out[key] = (out[key] ?? 0) + total;
        }
      }
    } catch (_) {
      // ponytail: a range Health Connect can't serve (e.g. history permission
      // missing for >30 days) is skipped; grant it and re-import for the rest.
    }
    return out;
  }

  Future<List<WeightEntry>> _weights(DateTime start, DateTime end) async {
    try {
      final points = await _health.getHealthDataFromTypes(
        types: [HealthDataType.WEIGHT],
        startTime: start,
        endTime: end,
      );
      return [
        for (final point in _health.removeDuplicates(points))
          if (point.value case final NumericHealthValue value)
            WeightEntry(
              atEpochMs: point.dateFrom.millisecondsSinceEpoch,
              kg: value.numericValue.toDouble(),
            ),
      ];
    } catch (_) {
      return const [];
    }
  }

  String _dateKey(DateTime time) {
    final month = time.month.toString().padLeft(2, '0');
    final day = time.day.toString().padLeft(2, '0');
    return '${time.year}-$month-$day';
  }
}

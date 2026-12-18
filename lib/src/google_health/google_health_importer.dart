import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import 'google_health_models.dart';

import 'package:insulink/src/google_health/sleep_nights.dart';

/// Outcome of reading Google Health metrics from Health Connect.
enum GoogleHealthImportResult { success, unavailable, denied }

/// Result of one Google Health read: per-day metrics + the most recent HR sample.
///
/// [sleepReadFailed] marks a read whose sleep part threw (Health Connect's
/// rate limit, most often): its [days] lack sleep for that reason, not
/// because there was none, so it must not count as an import. [readFailed]
/// marks a read where any part threw, so an empty result is not mistaken for
/// a span without data.
class GoogleHealthImport {
  final GoogleHealthImportResult result;
  final List<GoogleHealthDay> days;
  final int? latestHr;
  final int? latestHrAtMs;
  final bool sleepReadFailed;
  final bool readFailed;

  const GoogleHealthImport(
    this.result, {
    this.days = const [],
    this.latestHr,
    this.latestHrAtMs,
    this.sleepReadFailed = false,
    this.readFailed = false,
  });
}

/// Reads the Google Health-specific metrics from Google Health (Health Connect):
/// resting heart rate, sleep, respiratory rate (daily) and the latest heart rate.
/// The Google Health app syncs these into Health Connect, so this reuses the same
/// `health` plugin as HealthImporter, no BLE, no Google Health Web API. The
/// regular import reads the last [recentWindow]; everything older comes in once
/// through [importBetween] (`HealthHistoryBackfill`, docs/HEALTH_HISTORY.md).
class GoogleHealthImporter {
  final Health _health = Health();

  /// What every regular import reads again: long enough to pick up nights the
  /// band synced late, short enough to stay cheap every 15 minutes.
  static const recentWindow = Duration(days: 30);

  /// Sleep-stage types, in the SAME order as the [SleepStage] enum — the index
  /// into this list is the stage's enum index. Append only (see [SleepStage]).
  static const _stageTypes = [
    HealthDataType.SLEEP_DEEP,
    HealthDataType.SLEEP_REM,
    HealthDataType.SLEEP_LIGHT,
    HealthDataType.SLEEP_AWAKE,
    HealthDataType.SLEEP_AWAKE_IN_BED,
  ];

  /// Public so [HealthPermissions] can request these together with the activity
  /// types — one prompt instead of two disjoint ones.
  static const types = [
    HealthDataType.HEART_RATE,
    HealthDataType.RESTING_HEART_RATE,
    HealthDataType.SLEEP_SESSION,
    HealthDataType.RESPIRATORY_RATE,
    ..._stageTypes,
  ];
  static final _read = List.filled(types.length, HealthDataAccess.READ);

  /// Reads what has ALREADY been granted — never prompts. The Sport page
  /// refreshes these on open and every 5 min, so prompting here would ambush the
  /// user; asking is [HealthPermissions]' job, from the connect button.
  Future<GoogleHealthImport> import() {
    final now = DateTime.now();
    return _import(now.subtract(recentWindow), now, withLatestHr: true);
  }

  /// The day metrics of `[start, end]` without the pulse: one window of the
  /// history backfill.
  Future<GoogleHealthImport> importBetween(DateTime start, DateTime end) =>
      _import(start, end, withLatestHr: false);

  /// The last nights only, without the pulse: what the service's background
  /// import needs, at a fraction of the reads. Days before yesterday are
  /// dropped, since a night cut by the window start would look partial.
  Future<GoogleHealthImport> importRecent() async {
    final now = DateTime.now();
    final data = await importBetween(
      now.subtract(const Duration(days: 3)),
      now,
    );
    final since = _dateKey(DateTime.now().subtract(const Duration(days: 1)));
    return GoogleHealthImport(
      data.result,
      days: [
        for (final day in data.days)
          if (day.dateKey.compareTo(since) >= 0) day,
      ],
      sleepReadFailed: data.sleepReadFailed,
    );
  }

  Future<GoogleHealthImport> _import(
    DateTime start,
    DateTime now, {
    required bool withLatestHr,
  }) async {
    await _health.configure();
    if (await _health.getHealthConnectSdkStatus() !=
        HealthConnectSdkStatus.sdkAvailable) {
      return const GoogleHealthImport(GoogleHealthImportResult.unavailable);
    }
    if (await _health.hasPermissions(types, permissions: _read) != true) {
      return const GoogleHealthImport(GoogleHealthImportResult.denied);
    }
    final resting = await _dailyLast(
      HealthDataType.RESTING_HEART_RATE,
      start,
      now,
    );
    final respiratory = await _dailyLast(
      HealthDataType.RESPIRATORY_RATE,
      start,
      now,
    );
    final sleep = await _sleepMinutes(start, now);
    final segments = await _sleepSegments(start, now);
    final latest = withLatestHr
        ? await _latestHr(now.subtract(const Duration(days: 1)), now)
        : (hr: null, atMs: null);
    return GoogleHealthImport(
      GoogleHealthImportResult.success,
      days: _mergeDays(
        resting ?? const {},
        sleep ?? const {},
        respiratory ?? const {},
        segments ?? const {},
      ),
      latestHr: latest.hr,
      latestHrAtMs: latest.atMs,
      sleepReadFailed: sleep == null || segments == null,
      readFailed: [resting, respiratory, sleep, segments].contains(null),
    );
  }

  /// Whether Health Connect offers background reads but this app does not hold
  /// them. False where the feature does not exist: nothing to ask for there.
  Future<bool> backgroundReadsMissing() async {
    try {
      return await _health.isHealthDataInBackgroundAvailable() &&
          !await _health.isHealthDataInBackgroundAuthorized();
    } catch (error) {
      debugPrint('[gh-import] background access check failed: $error');
      return false;
    }
  }

  /// Whether Health Connect offers the "read past data" grant but this app
  /// does not hold it: without it every read stops 30 days before the first
  /// grant. False where the feature does not exist.
  Future<bool> historyReadsMissing() async {
    try {
      return await _health.isHealthDataHistoryAvailable() &&
          !await _health.isHealthDataHistoryAuthorized();
    } catch (error) {
      debugPrint('[gh-import] history access check failed: $error');
      return false;
    }
  }

  /// Per-day last numeric value of an instantaneous type (resting HR,
  /// breaths). Null when the read threw an error worth retrying (the rate
  /// limit); any other failure is a type Health Connect cannot serve, which is
  /// skipped while the others still read.
  Future<Map<String, int>?> _dailyLast(
    HealthDataType type,
    DateTime start,
    DateTime end,
  ) async {
    final out = <String, int>{};
    try {
      final points = await _health.getHealthDataFromTypes(
        types: [type],
        startTime: start,
        endTime: end,
      );
      for (final point in _health.removeDuplicates(points)) {
        final value = point.value;
        if (value is NumericHealthValue) {
          out[_dateKey(point.dateFrom.toLocal())] = value.numericValue.round();
        }
      }
    } catch (error) {
      debugPrint('[gh-import] ${type.name} read failed: $error');
      return error is HealthException && error.isRetryable ? null : out;
    }
    return out;
  }

  // Sleep minutes per wake-day, from SLEEP_SESSION durations. Two sessions
  // ending on one day (a night and a nap) keep the longer one, like the stage
  // timeline in [_byWakeDay]; the last one read used to win, so a nap could
  // replace the night. Null when the read threw.
  Future<Map<String, int>?> _sleepMinutes(DateTime start, DateTime end) async {
    final out = <String, int>{};
    try {
      final points = await _health.getHealthDataFromTypes(
        types: [HealthDataType.SLEEP_SESSION],
        startTime: start,
        endTime: end,
      );
      for (final point in points) {
        final minutes = point.dateTo.difference(point.dateFrom).inMinutes;
        final key = _dateKey(point.dateTo.toLocal());
        if (minutes > (out[key] ?? 0)) {
          out[key] = minutes;
        }
      }
    } catch (error) {
      debugPrint('[gh-import] sleep session read failed: $error');
      return null;
    }
    return out;
  }

  // Chronological stage segments per wake-day (keyed like the other metrics),
  // read once — the totals AND the hypnogram both derive from these. Null when
  // the read threw.
  Future<Map<String, List<SleepSegment>>?> _sleepSegments(
    DateTime start,
    DateTime end,
  ) async {
    final segments = <SleepSegment>[];
    try {
      final points = await _health.getHealthDataFromTypes(
        types: _stageTypes,
        startTime: start,
        endTime: end,
      );
      for (final point in _health.removeDuplicates(points)) {
        final index = _stageTypes.indexOf(point.type);
        if (index < 0 || !point.dateTo.isAfter(point.dateFrom)) {
          continue;
        }
        segments.add(
          SleepSegment(
            stage: SleepStage.values[index],
            startMs: point.dateFrom.millisecondsSinceEpoch,
            endMs: point.dateTo.millisecondsSinceEpoch,
          ),
        );
      }
    } catch (error) {
      debugPrint('[gh-import] sleep stage read failed: $error');
      return null;
    }
    return _byWakeDay(segments);
  }

  /// Whole sessions keyed by the day they END on, never single segments: a
  /// night across midnight stays one night on its wake-up day. Two sessions
  /// ending on one day (a night and a nap) keep the longer one, which is the
  /// night the sleep page is about.
  Map<String, List<SleepSegment>> _byWakeDay(List<SleepSegment> segments) {
    final byDay = <String, List<SleepSegment>>{};
    for (final night in SleepNights(segments).all) {
      final key = _dateKey(DateTime.fromMillisecondsSinceEpoch(night.endMs));
      final kept = byDay[key];
      if (kept == null ||
          night.endMs - night.first.startMs > kept.endMs - kept.first.startMs) {
        byDay[key] = night;
      }
    }
    return byDay;
  }

  // Per-stage minute totals of a night, summed from its segments.
  SleepStages _stageTotals(List<SleepSegment> segments) {
    final minutes = List.filled(SleepStage.values.length, 0);
    for (final segment in segments) {
      minutes[segment.stage.index] += Duration(
        milliseconds: segment.endMs - segment.startMs,
      ).inMinutes;
    }
    return SleepStages(
      deep: minutes[SleepStage.deep.index],
      rem: minutes[SleepStage.rem.index],
      light: minutes[SleepStage.light.index],
      awake: minutes[SleepStage.awake.index],
      restless: minutes[SleepStage.restless.index],
    );
  }

  /// Live HR poll: configures the plugin and returns the newest HEART_RATE
  /// sample from the last 15 min. Assumes permission is already granted (Google Health
  /// "connected") — Health Connect reads need only a Context, not an Activity,
  /// so this works from the foreground-service isolate.
  Future<({int? hr, int? atMs})> latestHeartRate() async {
    try {
      await _health.configure();
    } catch (error) {
      debugPrint('live-hr: configure failed: $error');
      return (hr: null, atMs: null);
    }
    final now = DateTime.now();
    return _latestHr(now.subtract(const Duration(minutes: 15)), now);
  }

  /// All HEART_RATE samples in `[start, end]`, ascending — the source for the
  /// intraday pulse curve (a rolling window, so it may cross midnight). Read live
  /// (not cached): a day of per-minute samples is large and Health Connect
  /// already keeps the history. [end] is clamped to now (no future samples).
  Future<List<({DateTime at, int bpm})>> heartRateBetween(
    DateTime start,
    DateTime end,
  ) async {
    try {
      await _health.configure();
    } catch (error) {
      debugPrint('intraday-hr: configure failed: $error');
      return const [];
    }
    final now = DateTime.now();
    final clampedEnd = end.isAfter(now) ? now : end;
    final out = <({DateTime at, int bpm})>[];
    try {
      final points = await _health.getHealthDataFromTypes(
        types: [HealthDataType.HEART_RATE],
        startTime: start,
        endTime: clampedEnd,
      );
      for (final point in _health.removeDuplicates(points)) {
        final value = point.value;
        if (value is NumericHealthValue) {
          out.add((
            at: point.dateFrom.toLocal(),
            bpm: value.numericValue.round(),
          ));
        }
      }
    } catch (error) {
      debugPrint('intraday-hr: read failed: $error');
    }
    out.sort((a, b) => a.at.compareTo(b.at));
    return out;
  }

  /// The newest HEART_RATE sample in `[start, end]`. `limit: 1` reads newest
  /// first and skips the plugin's 24 h look-back for records that began before
  /// [start]: without it one poll cost up to ~40 Health Connect calls, and the
  /// once-a-minute polls spent the read quota until every read threw, the
  /// sleep import's included.
  Future<({int? hr, int? atMs})> _latestHr(DateTime start, DateTime end) async {
    try {
      final points = await _health.getHealthDataFromTypes(
        types: [HealthDataType.HEART_RATE],
        startTime: start,
        endTime: end,
        limit: 1,
      );
      HealthDataPoint? latest;
      for (final point in points) {
        if (latest == null || point.dateFrom.isAfter(latest.dateFrom)) {
          latest = point;
        }
      }
      final value = latest?.value;
      if (value is NumericHealthValue) {
        return (
          hr: value.numericValue.round(),
          atMs: latest!.dateFrom.millisecondsSinceEpoch,
        );
      }
    } catch (error) {
      debugPrint('live-hr: read failed: $error');
    }
    return (hr: null, atMs: null);
  }

  List<GoogleHealthDay> _mergeDays(
    Map<String, int> resting,
    Map<String, int> sleep,
    Map<String, int> respiratory,
    Map<String, List<SleepSegment>> segments,
  ) {
    final keys = {
      ...resting.keys,
      ...sleep.keys,
      ...respiratory.keys,
      ...segments.keys,
    };
    final days = [
      for (final key in keys)
        GoogleHealthDay(
          dateKey: key,
          restingHr: resting[key],
          sleepMinutes: sleep[key],
          respiratoryRate: respiratory[key],
          sleepStages: segments[key] == null
              ? null
              : _stageTotals(segments[key]!),
          sleepTimeline: segments[key],
        ),
    ];
    days.sort((a, b) => a.dateKey.compareTo(b.dateKey));
    return days;
  }

  String _dateKey(DateTime time) {
    final month = time.month.toString().padLeft(2, '0');
    final day = time.day.toString().padLeft(2, '0');
    return '${time.year}-$month-$day';
  }
}

import 'package:insulink/src/google_health/google_health_models.dart';

/// Folds days from elsewhere into the day archive without ever erasing a
/// metric the archive already holds.
///
/// Health Connect answers a failed read with an empty list (the `health`
/// plugin swallows every exception), so a missing metric in a fresh read is not
/// evidence that the metric is gone. Replacing whole days used to let one
/// failed sleep read wipe the stored sleep of every day that still got a
/// resting pulse, and the full-replace account sync then carried the loss to
/// the server. So the merge works per metric: a value only ever replaces a
/// value, never a gap.
class GoogleHealthArchiveMerge {
  const GoogleHealthArchiveMerge(this.archive);

  final List<GoogleHealthDay> archive;

  /// Days just read from Health Connect: their values win, a metric they lack
  /// keeps the archived one.
  List<GoogleHealthDay> withFresh(List<GoogleHealthDay> fresh) =>
      _combine(fresh, (archived, incoming) => _layer(incoming, archived));

  /// Days pulled from the account: they only fill what this device lacks, so a
  /// night read here whose push never landed survives the older account copy.
  List<GoogleHealthDay> withAccount(List<GoogleHealthDay> account) =>
      _combine(account, (archived, incoming) => _layer(archived, incoming));

  /// The archive with [incoming] folded in by date, sorted by date.
  List<GoogleHealthDay> _combine(
    List<GoogleHealthDay> incoming,
    GoogleHealthDay Function(GoogleHealthDay, GoogleHealthDay) pick,
  ) {
    final byKey = {for (final day in archive) day.dateKey: day};
    for (final day in incoming) {
      final archived = byKey[day.dateKey];
      byKey[day.dateKey] = archived == null ? day : pick(archived, day);
    }
    return byKey.values.toList()
      ..sort((first, second) => first.dateKey.compareTo(second.dateKey));
  }

  /// One day from [top]'s metrics, each gap filled from [bottom].
  GoogleHealthDay _layer(GoogleHealthDay top, GoogleHealthDay bottom) =>
      GoogleHealthDay(
        dateKey: top.dateKey,
        restingHr: top.restingHr ?? bottom.restingHr,
        sleepMinutes: top.sleepMinutes ?? bottom.sleepMinutes,
        respiratoryRate: top.respiratoryRate ?? bottom.respiratoryRate,
        sleepStages: top.sleepStages ?? bottom.sleepStages,
        sleepTimeline: top.sleepTimeline ?? bottom.sleepTimeline,
      );
}

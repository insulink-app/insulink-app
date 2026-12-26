/// How much time the heart-rate page shows at once.
enum HeartRateInterval { day, week, month }

/// One calendar week (Monday to Sunday) or one calendar month in local time,
/// the stretch the week and month views of the heart-rate page sum up.
///
/// Every edge is rebuilt from the calendar date rather than by adding a
/// [Duration]: a stretch holding a daylight saving change is an hour longer or
/// shorter, and an absolute step would slide off midnight.
class HeartRatePeriod {
  HeartRatePeriod.week(DateTime moment)
    : monthly = false,
      start = DateTime(
        moment.year,
        moment.month,
        moment.day - (moment.weekday - DateTime.monday),
      );

  HeartRatePeriod.month(DateTime moment)
    : monthly = true,
      start = DateTime(moment.year, moment.month);

  /// The week or month [moment] falls in. [HeartRateInterval.day] has no
  /// period and reads as a week.
  factory HeartRatePeriod.of(HeartRateInterval interval, DateTime moment) =>
      interval == HeartRateInterval.month
      ? HeartRatePeriod.month(moment)
      : HeartRatePeriod.week(moment);

  final bool monthly;

  /// Local midnight of the first day.
  final DateTime start;

  /// Local midnight after the last day, the first moment outside.
  DateTime get end => monthly
      ? DateTime(start.year, start.month + 1)
      : DateTime(start.year, start.month, start.day + 7);

  DateTime get lastDay => dayAt(dayCount - 1);

  int get dayCount => DateTime.utc(
    end.year,
    end.month,
    end.day,
  ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;

  /// Local midnight of the day [index] days after the first.
  DateTime dayAt(int index) =>
      DateTime(start.year, start.month, start.day + index);

  HeartRatePeriod get previous => monthly
      ? HeartRatePeriod.month(DateTime(start.year, start.month - 1))
      : HeartRatePeriod.week(dayAt(-7));

  HeartRatePeriod get next =>
      monthly ? HeartRatePeriod.month(end) : HeartRatePeriod.week(end);

  bool contains(DateTime moment) =>
      !moment.isBefore(start) && moment.isBefore(end);

  @override
  bool operator ==(Object other) =>
      other is HeartRatePeriod &&
      other.monthly == monthly &&
      other.start == start;

  @override
  int get hashCode => Object.hash(monthly, start);
}

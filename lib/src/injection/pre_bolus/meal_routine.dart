import '../../place/geo_place.dart';

/// A meal the user keeps eating around the same time when they are at the same
/// place (`docs/PRE_BOLUS.md`). The time is either on the clock or counted from
/// getting up ([afterWakeMinutes]).
class MealRoutine {
  const MealRoutine({
    required this.minuteOfDay,
    required this.carbs,
    required this.place,
    this.eatenDays = 0,
    this.askedDays = 0,
    this.afterWakeMinutes,
    this.wakeSpan,
    this.weekdays = everyDay,
  });

  /// The usual start, minutes after local midnight (median of the meals). For a
  /// routine that follows the wake-up, the start on the day it was placed on
  /// ([on]), or the median of the meals while it is not.
  final int minuteOfDay;

  /// The usual size in grams (median of the meals).
  final double carbs;

  /// Where the user is when the offer for it comes.
  final GeoPlace place;

  /// On how many days like those in [weekdays] a meal followed, out of those
  /// it was looked for on. What the routine rests on, for showing it.
  final int eatenDays;
  final int askedDays;

  /// How many minutes after getting up the meal comes, null on the clock.
  final int? afterWakeMinutes;

  /// The earliest and latest wake-up, in minutes after midnight, the meal was
  /// seen after.
  final ({int from, int to})? wakeSpan;

  /// The weekdays it holds on (`DateTime.monday` to `DateTime.sunday`).
  final Set<int> weekdays;

  static const Set<int> everyDay = {1, 2, 3, 4, 5, 6, 7};

  /// How far outside [wakeSpan] a wake-up may lie and still lead to the meal.
  static const int wakeSlackMinutes = 30;

  bool get followsWakeUp => afterWakeMinutes != null;

  /// The moment the offer opens on the day of [day].
  DateTime offerOn(DateTime day, Duration lead) =>
      DateTime(day.year, day.month, day.day, 0, minuteOfDay - lead.inMinutes);

  /// This routine on a day the user got up at [wake]. A clock routine is the
  /// same every day. One that follows the wake-up moves with it, and is not
  /// there without a wake-up, or after one at an hour it was never seen after:
  /// a short night awake is no morning.
  MealRoutine? on(DateTime? wake) {
    final offset = afterWakeMinutes;
    if (offset == null) {
      return this;
    }
    if (wake == null || !_isUsualWake(wake.hour * 60 + wake.minute)) {
      return null;
    }
    return copyWith(minuteOfDay: wake.hour * 60 + wake.minute + offset);
  }

  MealRoutine copyWith({
    int? minuteOfDay,
    int? eatenDays,
    int? askedDays,
    Set<int>? weekdays,
  }) => MealRoutine(
    minuteOfDay: minuteOfDay ?? this.minuteOfDay,
    carbs: carbs,
    place: place,
    eatenDays: eatenDays ?? this.eatenDays,
    askedDays: askedDays ?? this.askedDays,
    afterWakeMinutes: afterWakeMinutes,
    wakeSpan: wakeSpan,
    weekdays: weekdays ?? this.weekdays,
  );

  /// Whether [other] is this meal found on other days: same place, same
  /// anchor, about the same time.
  bool isSameMealAs(MealRoutine other) =>
      place.isNear(other.place) &&
      followsWakeUp == other.followsWakeUp &&
      (minuteOfDay - other.minuteOfDay).abs() <= sameMealMinutes;

  /// This routine holding on the days of [other] as well.
  MealRoutine joinedWith(MealRoutine other) => copyWith(
    eatenDays: eatenDays + other.eatenDays,
    askedDays: askedDays + other.askedDays,
    weekdays: {...weekdays, ...other.weekdays},
  );

  static const int sameMealMinutes = 30;

  bool _isUsualWake(int minute) {
    final span = wakeSpan;
    return span != null &&
        minute >= span.from - wakeSlackMinutes &&
        minute <= span.to + wakeSlackMinutes;
  }
}

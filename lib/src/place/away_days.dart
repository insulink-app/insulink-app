import 'geo_place.dart';
import 'place_history.dart';

/// Which weekdays the user usually spends away from home (`docs/PRE_BOLUS.md`).
///
/// Learned from where the user was, not assumed from the calendar: a day is
/// away when [awayTime] of its daytime was spent somewhere other than home,
/// and a weekday is an away day when at least half of its last [occurrences]
/// with known places were. Someone working Tuesday to Saturday gets those
/// five, someone working from home none, and without a known home no day is
/// away from it.
class AwayDays {
  AwayDays(this._places, {required DateTime today})
    : _today = DateTime(today.year, today.month, today.day);

  final PlaceHistory _places;
  final DateTime _today;
  final Map<int, bool> _byWeekday = {};
  late final GeoPlace? _home = _places.home;

  static const int occurrences = 8;
  static const Duration awayTime = Duration(hours: 4);

  /// Daytime is when a working day is spent: from 07:00, for 12 hours.
  static const int _dayStartHour = 7;
  static const Duration _daytime = Duration(hours: 12);

  /// A day with fewer known minutes says nothing.
  static const Duration _known = Duration(hours: 1);

  /// Whether [weekday] (`DateTime.monday` to `DateTime.sunday`) is usually
  /// spent away.
  bool isAwayOn(int weekday) =>
      _byWeekday.putIfAbsent(weekday, () => _learn(weekday));

  /// The weekdays that are away days, or those that are not.
  Set<int> weekdays({required bool away}) => {
    for (var weekday = DateTime.monday; weekday <= DateTime.sunday; weekday++)
      if (isAwayOn(weekday) == away) weekday,
  };

  bool _learn(int weekday) {
    final days = [for (final day in _lastOccurrences(weekday)) ?_wasAway(day)];
    return days.isNotEmpty &&
        days.where((away) => away).length * 2 >= days.length;
  }

  Iterable<DateTime> _lastOccurrences(int weekday) sync* {
    final back = (_today.weekday - weekday - 1) % 7 + 1;
    for (var week = 0; week < occurrences; week++) {
      yield DateTime(_today.year, _today.month, _today.day - back - 7 * week);
    }
  }

  /// Whether the user spent [day] away, null when too little of it is known.
  bool? _wasAway(DateTime day) {
    final start = DateTime(day.year, day.month, day.day, _dayStartHour);
    final known = _overlapMs(start, (place) => true);
    if (known < _known.inMilliseconds) {
      return null;
    }
    return _overlapMs(start, _isAway) >= awayTime.inMilliseconds;
  }

  /// How much of the daytime from [start] was spent at places [counted].
  int _overlapMs(DateTime start, bool Function(GeoPlace) counted) => _places
      .stays
      .where((stay) => counted(stay.place))
      .fold(0, (sum, stay) => sum + stay.overlapMs(start, _daytime));

  bool _isAway(GeoPlace place) {
    final home = _home;
    return home != null && !home.isNear(place);
  }
}

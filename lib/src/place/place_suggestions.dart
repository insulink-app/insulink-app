import 'geo_place.dart';
import 'place_history.dart';

/// A place the user is at often and has not named yet.
class PlaceSuggestion {
  const PlaceSuggestion({
    required this.place,
    required this.days,
    required this.time,
    this.isHome = false,
  });

  final GeoPlace place;

  /// On how many days, and how long in all.
  final int days;
  final Duration time;

  /// Whether the user's nights are spent here.
  final bool isHome;
}

/// Reads the [PlaceSuggestion]s off a history whose named places are resolved
/// ([PlaceHistory.namedBy]), the most visited first.
class PlaceSuggestionFinder {
  const PlaceSuggestionFinder(this._history);

  final PlaceHistory _history;

  static const int minDays = 3;
  static const Duration minTime = Duration(hours: 2);
  static const int most = 5;

  List<PlaceSuggestion> find() {
    final home = _history.home;
    final found = [
      for (final stays in _clusters())
        PlaceSuggestion(
          place: stays.first.place,
          days: _history.daysAt(stays.first.place).length,
          time: _total(stays),
          isHome: home != null && home.isNear(stays.first.place),
        ),
    ];
    return (found.where(_isOften).toList()
          ..sort((one, other) => other.time.compareTo(one.time)))
        .take(most)
        .toList();
  }

  bool _isOften(PlaceSuggestion place) =>
      place.days >= minDays && place.time >= minTime;

  /// Unnamed visits by place. The longest opens each group, because the middle
  /// of a long stay is the best guess at where the place really is.
  List<List<PlaceStay>> _clusters() {
    final visits =
        _history.stays
            .where(
              (stay) =>
                  stay.place.namedId == null && stay.lasts(PlaceHistory.visit),
            )
            .toList()
          ..sort((one, other) => _length(other) - _length(one));
    final groups = <List<PlaceStay>>[];
    for (final stay in visits) {
      final known = groups
          .where((group) => group.first.place.isNear(stay.place))
          .firstOrNull;
      known == null ? groups.add([stay]) : known.add(stay);
    }
    return groups;
  }

  int _length(PlaceStay stay) => stay.toMs - stay.fromMs;

  Duration _total(List<PlaceStay> stays) =>
      Duration(milliseconds: stays.fold(0, (sum, stay) => sum + _length(stay)));
}

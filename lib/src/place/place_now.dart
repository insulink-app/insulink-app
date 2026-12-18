import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/place_history.dart';

/// Where the user is right now, for the pre-bolus offer.
///
/// The stay closest in time when one lies within [PlaceHistory.tolerance].
/// Otherwise, in the morning, the place of the newest stay when it ended last
/// evening or later and no fix came since: the phone takes no fix while it
/// lies still, so after a night at home the first fix often comes only once
/// the user leaves, and breakfast would find no place at all.
class PlaceNow {
  const PlaceNow(this._history);

  final PlaceHistory _history;

  /// A stay ending from this hour of the previous day on was slept at.
  static const int _eveningHour = 18;

  /// From this hour on the night's place no longer counts.
  static const int _morningEndHour = 12;

  GeoPlace? at(DateTime now) => _history.placeAt(now) ?? _sleptAt(now);

  /// ponytail: "no fix since the evening" reads as "still there". A phone
  /// that moved without fixes (location only while in use) claims the same;
  /// the onboarding asks for location all the time for that reason.
  GeoPlace? _sleptAt(DateTime now) {
    final newest = _history.stays.lastOrNull;
    final evening = DateTime(now.year, now.month, now.day - 1, _eveningHour);
    if (newest == null ||
        now.hour >= _morningEndHour ||
        newest.toMs < evening.millisecondsSinceEpoch ||
        newest.toMs > now.millisecondsSinceEpoch) {
      return null;
    }
    return newest.place;
  }
}

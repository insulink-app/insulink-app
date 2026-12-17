import 'dart:math';

/// Somewhere the user was, or a place they named (`docs/PLACES.md`).
class GeoPlace {
  const GeoPlace(this.latitude, this.longitude, {this.namedId});

  final double latitude;
  final double longitude;

  /// The [NamedPlace] this lies in, which then decides what is the same place.
  final String? namedId;

  /// Two unnamed places closer than this are the same one. Wide enough for GPS jitter
  /// indoors and a different table in the same canteen, narrow enough that the
  /// lecture hall next door is not the kitchen at home.
  static const double sameRadiusMeters = 250;

  static const double _earthRadiusMeters = 6371000;

  /// Great-circle distance (haversine).
  double metersTo(GeoPlace other) {
    final latA = _radians(latitude);
    final latB = _radians(other.latitude);
    final deltaLat = latB - latA;
    final deltaLng = _radians(other.longitude - longitude);
    final chord =
        pow(sin(deltaLat / 2), 2) +
        cos(latA) * cos(latB) * pow(sin(deltaLng / 2), 2);
    return 2 * _earthRadiusMeters * asin(sqrt(chord));
  }

  /// Whether both are the same place: the same named one, or two unnamed ones
  /// close together. The user drew the border of a named place, so what is
  /// outside it is elsewhere, however close.
  bool isNear(GeoPlace other) {
    if (namedId != null || other.namedId != null) {
      return namedId == other.namedId;
    }
    return metersTo(other) <= sameRadiusMeters;
  }

  double _radians(double degrees) => degrees * pi / 180;
}

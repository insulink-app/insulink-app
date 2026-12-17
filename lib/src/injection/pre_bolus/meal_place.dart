import 'dart:math';

/// Somewhere the user was, compared by distance (`docs/PRE_BOLUS.md`).
class MealPlace {
  const MealPlace(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  /// Two places closer than this are the same one. Wide enough for GPS jitter
  /// indoors and a different table in the same canteen, narrow enough that the
  /// lecture hall next door is not the kitchen at home.
  static const double sameRadiusMeters = 250;

  static const double _earthRadiusMeters = 6371000;

  /// Great-circle distance (haversine).
  double metersTo(MealPlace other) {
    final latA = _radians(latitude);
    final latB = _radians(other.latitude);
    final deltaLat = latB - latA;
    final deltaLng = _radians(other.longitude - longitude);
    final chord =
        pow(sin(deltaLat / 2), 2) +
        cos(latA) * cos(latB) * pow(sin(deltaLng / 2), 2);
    return 2 * _earthRadiusMeters * asin(sqrt(chord));
  }

  bool isNear(MealPlace other) => metersTo(other) <= sameRadiusMeters;

  double _radians(double degrees) => degrees * pi / 180;
}

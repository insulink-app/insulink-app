import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../nutrition/meal/meal.dart';
import '../../sport/training/cardio_models.dart';
import 'meal_routine.dart';

/// Where the user was shortly before a meal (`docs/PRE_BOLUS.md`).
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

  List<double> toJson() => [latitude, longitude];
}

/// Reads places off the background location log (`SportStore.loadLocationLog`),
/// which is kept in time order.
class PlaceLookup {
  const PlaceLookup(this._log);

  final List<TrackPoint> _log;

  /// A fix further than this from the asked moment says nothing about it.
  static const Duration tolerance = Duration(minutes: 15);

  /// The fix closest to [moment], or null when none is within [tolerance].
  MealPlace? placeAt(DateTime moment) {
    final target = moment.millisecondsSinceEpoch;
    TrackPoint? best;
    for (final fix in _log) {
      if (best == null ||
          (fix.tMs - target).abs() < (best.tMs - target).abs()) {
        best = fix;
      }
    }
    if (best == null || (best.tMs - target).abs() > tolerance.inMilliseconds) {
      return null;
    }
    return MealPlace(best.lat, best.lng);
  }
}

/// The place of each meal, by [Meal.logKey], kept on this device.
///
/// The location log only reaches back a few days, so a meal's place is read off
/// it while it still can be and kept here; the meal log itself carries no place
/// (that would change the sync contract). Entries of meals that left the log are
/// dropped on the next save.
class MealPlaceStore {
  const MealPlaceStore();

  static const _key = 'injection.meal_places';

  FlutterSecureStorage get _storage => const FlutterSecureStorage();

  Future<Map<int, MealPlace>> load() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) {
      return {};
    }
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return json.map((key, value) => MapEntry(int.parse(key), _place(value)));
  }

  /// Adds the place of every routine candidate in [meals] the log still knows
  /// and the store does not, and forgets meals no longer logged.
  Future<Map<int, MealPlace>> resolve(
    List<Meal> meals,
    PlaceLookup lookup,
  ) async {
    final known = await load();
    final places = <int, MealPlace>{
      for (final meal in meals)
        if (meal.carbs >= MealRoutineFinder.minCarbs)
          meal.logKey:
              ?known[meal.logKey] ??
              lookup.placeAt(meal.time.subtract(MealRoutineFinder.lead)),
    };
    await _storage.write(key: _key, value: _encode(places));
    return places;
  }

  MealPlace _place(Object? json) {
    final pair = (json as List).cast<num>();
    return MealPlace(pair[0].toDouble(), pair[1].toDouble());
  }

  String _encode(Map<int, MealPlace> places) =>
      jsonEncode(places.map((key, place) => MapEntry('$key', place.toJson())));
}

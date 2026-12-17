import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'geo_place.dart';

/// A place the user named, with the border they drew around it.
class NamedPlace {
  const NamedPlace({
    required this.id,
    required this.name,
    required this.center,
    required this.radiusMeters,
  });

  /// A place not saved yet, with an id of its own.
  factory NamedPlace.create({
    required String name,
    required GeoPlace center,
    required int radiusMeters,
  }) => NamedPlace(
    id: DateTime.now().microsecondsSinceEpoch.toRadixString(36),
    name: name,
    center: center,
    radiusMeters: radiusMeters,
  );

  factory NamedPlace.fromJson(Map<String, dynamic> json) => NamedPlace(
    id: json['id'] as String,
    name: json['name'] as String,
    center: GeoPlace(
      (json['lat'] as num).toDouble(),
      (json['lng'] as num).toDouble(),
    ),
    radiusMeters: json['radius'] as int,
  );

  final String id;
  final String name;
  final GeoPlace center;
  final int radiusMeters;

  /// Below 50 m the jitter of a fix indoors already leaves the circle.
  static const int minRadiusMeters = 50;
  static const int maxRadiusMeters = 1000;
  static const int radiusStepMeters = 50;
  static const int defaultRadiusMeters = 150;

  bool contains(GeoPlace point) => center.metersTo(point) <= radiusMeters;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lat': center.latitude,
    'lng': center.longitude,
    'radius': radiusMeters,
  };
}

/// Every place the user named.
class NamedPlaces {
  const NamedPlaces(this.all);

  final List<NamedPlace> all;

  /// [point] as the named place it lies in, or itself when it lies in none.
  /// Where two overlap, the one whose centre is closer wins.
  GeoPlace resolve(GeoPlace point) {
    final around = all.where((place) => place.contains(point)).toList()
      ..sort(
        (one, other) =>
            one.center.metersTo(point).compareTo(other.center.metersTo(point)),
      );
    final place = around.firstOrNull;
    if (place == null) {
      return GeoPlace(point.latitude, point.longitude);
    }
    return GeoPlace(
      place.center.latitude,
      place.center.longitude,
      namedId: place.id,
    );
  }

  NamedPlace? byId(String? id) =>
      all.where((place) => place.id == id).firstOrNull;

  /// With [place] added, or in the spot of the one it replaces.
  NamedPlaces withPlace(NamedPlace place) => NamedPlaces(
    byId(place.id) == null
        ? [...all, place]
        : [for (final known in all) known.id == place.id ? place : known],
  );

  NamedPlaces without(NamedPlace place) => NamedPlaces([
    for (final known in all)
      if (known.id != place.id) known,
  ]);
}

/// The [NamedPlaces], kept on this device only. The UI writes them, the service
/// isolate reads them fresh.
class NamedPlaceStore {
  const NamedPlaceStore();

  static const _key = 'place.named';

  FlutterSecureStorage get _storage => const FlutterSecureStorage();

  Future<NamedPlaces> load() async => parse(await _storage.read(key: _key));

  /// What is stored, as it is: cheap to compare for "has anything changed".
  Future<String> raw() async => await _storage.read(key: _key) ?? '';

  /// None when nothing is stored or it cannot be read.
  NamedPlaces parse(String? raw) {
    if (raw == null || raw.isEmpty) {
      return const NamedPlaces([]);
    }
    try {
      final json = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      return NamedPlaces(json.map(NamedPlace.fromJson).toList());
    } on Object {
      return const NamedPlaces([]);
    }
  }

  Future<void> save(NamedPlaces places) => _storage.write(
    key: _key,
    value: jsonEncode([for (final place in places.all) place.toJson()]),
  );
}

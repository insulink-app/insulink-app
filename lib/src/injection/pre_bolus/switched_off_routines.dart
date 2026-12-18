import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../place/geo_place.dart';
import 'meal_routine.dart';

/// A routine the user switched off, kept by what still identifies it when it
/// is learned again an hour later: the place, whether it follows the wake-up,
/// and its time (the clock minute, or the minutes after getting up).
class SwitchedOffRoutine {
  const SwitchedOffRoutine({
    required this.place,
    required this.followsWakeUp,
    required this.minute,
  });

  factory SwitchedOffRoutine.of(MealRoutine routine) => SwitchedOffRoutine(
    place: routine.place,
    followsWakeUp: routine.followsWakeUp,
    minute: _minuteOf(routine),
  );

  factory SwitchedOffRoutine.fromJson(Map<String, dynamic> json) =>
      SwitchedOffRoutine(
        place: GeoPlace(
          (json['lat'] as num).toDouble(),
          (json['lng'] as num).toDouble(),
          namedId: json['named_id'] as String?,
        ),
        followsWakeUp: json['wake'] as bool,
        minute: json['minute'] as int,
      );

  final GeoPlace place;
  final bool followsWakeUp;
  final int minute;

  /// How far a re-learned routine's time may have moved and still be this one:
  /// as far as the meals of one routine lie apart.
  static const int sameTimeMinutes = 30;

  bool matches(MealRoutine routine) =>
      routine.followsWakeUp == followsWakeUp &&
      (_minuteOf(routine) - minute).abs() <= sameTimeMinutes &&
      _isSamePlace(routine.place);

  /// The same named place, or within the radius of the stored one. The
  /// coordinates still match after the place was named, and on a phone that
  /// does not know the name.
  bool _isSamePlace(GeoPlace other) =>
      (place.namedId != null && place.namedId == other.namedId) ||
      place.metersTo(other) <= GeoPlace.sameRadiusMeters;

  static int _minuteOf(MealRoutine routine) =>
      routine.afterWakeMinutes ?? routine.minuteOfDay;

  Map<String, dynamic> toJson() => {
    'lat': place.latitude,
    'lng': place.longitude,
    'named_id': ?place.namedId,
    'wake': followsWakeUp,
    'minute': minute,
  };
}

/// The routines the user switched off (`docs/PRE_BOLUS.md`). A learned routine
/// cannot be deleted, it would be found again, so it is switched off instead:
/// it brings no offer and stays in the list to be switched on again.
///
/// Read fresh by both isolates, and synced with the other settings.
class SwitchedOffRoutines {
  const SwitchedOffRoutines(this._entries);

  const SwitchedOffRoutines.none() : _entries = const [];

  final List<SwitchedOffRoutine> _entries;

  static const storageKey = 'pre_bolus_routines_off';
  static const _storage = FlutterSecureStorage();

  /// Nothing switched off when nothing is stored or it cannot be read.
  static Future<SwitchedOffRoutines> load() async {
    try {
      final list = jsonDecode(await loadRaw()) as List;
      return SwitchedOffRoutines([
        for (final entry in list.cast<Map<String, dynamic>>())
          SwitchedOffRoutine.fromJson(entry),
      ]);
    } on Object {
      return const SwitchedOffRoutines.none();
    }
  }

  static Future<String> loadRaw() async =>
      await _storage.read(key: storageKey) ?? '[]';

  bool isOff(MealRoutine routine) =>
      _entries.any((entry) => entry.matches(routine));

  /// These with [routine] switched [off], or on again.
  SwitchedOffRoutines switched(MealRoutine routine, {required bool off}) =>
      SwitchedOffRoutines([
        for (final entry in _entries)
          if (!entry.matches(routine)) entry,
        if (off) SwitchedOffRoutine.of(routine),
      ]);

  Future<void> save() => _storage.write(
    key: storageKey,
    value: jsonEncode([for (final entry in _entries) entry.toJson()]),
  );
}

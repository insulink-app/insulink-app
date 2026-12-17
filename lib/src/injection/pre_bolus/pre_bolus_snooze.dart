import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../place/geo_place.dart';
import 'meal_routine.dart';

/// A pre-bolus offer the user put off from its notification
/// (`docs/PRE_BOLUS.md`).
///
/// Only the meal and the time are kept, never the dose: the offer that comes
/// back is sized for the glucose and the insulin on board of that moment.
class PreBolusSnooze {
  const PreBolusSnooze({required this.routine, this.dueAt});

  final MealRoutine routine;

  /// When to offer again. Null while the offer stands and was not put off.
  final DateTime? dueAt;

  /// How long after [dueAt] the offer may still come back. A reading that does
  /// not allow it may recover, but a meal this late is no longer the one.
  static const Duration openFor = Duration(minutes: 15);

  PreBolusSnooze until(DateTime moment) =>
      PreBolusSnooze(routine: routine, dueAt: moment);

  bool isDue(DateTime now) {
    final due = dueAt;
    return due != null && !now.isBefore(due) && !isOver(now);
  }

  bool isOver(DateTime now) {
    final due = dueAt;
    return due != null && now.difference(due) > openFor;
  }

  String encode() => jsonEncode({
    'minute': routine.minuteOfDay,
    'carbs': routine.carbs,
    'place': [routine.place.latitude, routine.place.longitude],
    'due': ?dueAt?.millisecondsSinceEpoch,
  });

  /// Null when [raw] is absent or malformed.
  static PreBolusSnooze? parse(String? raw) {
    if (raw == null) {
      return null;
    }
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final place = (json['place'] as List).cast<num>();
      final due = json['due'] as int?;
      return PreBolusSnooze(
        routine: MealRoutine(
          minuteOfDay: json['minute'] as int,
          carbs: (json['carbs'] as num).toDouble(),
          place: GeoPlace(place[0].toDouble(), place[1].toDouble()),
        ),
        dueAt: due == null ? null : DateTime.fromMillisecondsSinceEpoch(due),
      );
    } on Object {
      return null;
    }
  }
}

/// The last offer, so putting it off knows what was offered, across service
/// restarts too.
class PreBolusSnoozeStore {
  const PreBolusSnoozeStore();

  static const _key = 'injection.pre_bolus_snooze';

  FlutterSecureStorage get _storage => const FlutterSecureStorage();

  Future<PreBolusSnooze?> load() async =>
      PreBolusSnooze.parse(await _storage.read(key: _key));

  Future<void> save(PreBolusSnooze snooze) =>
      _storage.write(key: _key, value: snooze.encode());

  Future<void> clear() => _storage.delete(key: _key);
}

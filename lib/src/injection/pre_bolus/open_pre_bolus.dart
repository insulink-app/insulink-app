import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../nutrition/meal/meal.dart';
import '../active_insulin.dart';

/// A pre-bolus given from the offer, waiting for the meal it was meant for
/// (`docs/PRE_BOLUS.md`).
///
/// The dose itself is in the meal log as a carb-free entry, so insulin on
/// board sees it from the first minute. This record is what tells the
/// calculator that entry belongs to the NEXT meal: without it the meal's own
/// bolus would cover the carbs a second time, because the calculator never
/// takes insulin on board off the meal part of a dose.
class OpenPreBolus {
  const OpenPreBolus({
    required this.mealKey,
    required this.units,
    required this.at,
    this.warned = false,
  });

  /// [Meal.logKey] of the carb-free entry the dose was logged as.
  final int mealKey;
  final double units;
  final DateTime at;

  /// Whether the "no meal yet" warning is already up.
  final bool warned;

  /// Past this the pre-bolus is just insulin that was given, no longer credit
  /// for a meal: the insulin is mostly gone, and a meal this late is not the
  /// one it was offered for.
  static const Duration lifetime = Duration(hours: 2);

  /// When a pre-bolus with no meal after it gets the warning.
  static const Duration unmatchedAfter = Duration(minutes: 30);

  /// A logged meal this big means the user is eating.
  static const double mealCarbs = 10;

  /// The logged pre-bolus entry while it still waits for its meal, else null:
  /// too old, deleted from the log, or already counted for a meal
  /// ([Meal.splitOf]). A snack logged in between does not use it up, rescue
  /// carbs least of all: only the calculator links it to a meal.
  Meal? waitingEntry(List<Meal> meals, {DateTime? now}) {
    final moment = now ?? DateTime.now();
    if (moment.difference(at) > lifetime) {
      return null;
    }
    return meals
        .where((meal) => meal.logKey == mealKey && meal.splitOf == null)
        .firstOrNull;
  }

  /// Once, [unmatchedAfter] in, when nothing was eaten since.
  bool needsWarning(List<Meal> meals, DateTime now) =>
      !warned &&
      now.difference(at) >= unmatchedAfter &&
      !mealFollowed(meals) &&
      waitingEntry(meals, now: now) != null;

  OpenPreBolus markWarned() =>
      OpenPreBolus(mealKey: mealKey, units: units, at: at, warned: true);

  /// Whether anything was eaten since.
  bool mealFollowed(List<Meal> meals) =>
      meals.any((meal) => meal.carbs >= mealCarbs && meal.time.isAfter(at));

  String encode() => jsonEncode({
    'meal_key': mealKey,
    'units': units,
    'at': at.millisecondsSinceEpoch,
    'warned': warned,
  });

  /// Null when [raw] is absent or malformed: a record nobody can read must not
  /// take insulin off a meal.
  static OpenPreBolus? parse(String? raw) {
    if (raw == null) {
      return null;
    }
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return OpenPreBolus(
        mealKey: json['meal_key'] as int,
        units: (json['units'] as num).toDouble(),
        at: DateTime.fromMillisecondsSinceEpoch(json['at'] as int),
        warned: json['warned'] as bool? ?? false,
      );
    } on Object {
      return null;
    }
  }
}

/// The one open record, shared across isolates through secure storage.
class OpenPreBolusStore {
  const OpenPreBolusStore();

  static const _key = 'injection.open_pre_bolus';

  FlutterSecureStorage get _storage => const FlutterSecureStorage();

  Future<void> save(OpenPreBolus record) =>
      _storage.write(key: _key, value: record.encode());

  Future<OpenPreBolus?> load() async =>
      OpenPreBolus.parse(await _storage.read(key: _key));

  Future<void> clear() => _storage.delete(key: _key);
}

/// What a waiting pre-bolus takes off the meal the calculator is dosing.
///
/// The dose a meal needs is its carbs plus the correction minus everything
/// still acting. The calculator leaves the meal part untouched by insulin on
/// board, so the pre-bolus is moved out of insulin on board and taken off the
/// whole suggestion instead, at what of it is still acting: the part already
/// spent shows in the glucose the correction starts from.
class PreBolusCredit {
  const PreBolusCredit(this.entry, this.insulinDuration);

  final Meal? entry;
  final Duration insulinDuration;

  double activeUnits({DateTime? now}) {
    final waiting = entry;
    if (waiting == null) {
      return 0;
    }
    return ActiveInsulin(insulinDuration).units([waiting], now: now);
  }

  /// The calculator's suggestion with the pre-bolus counted as part of it.
  /// [calculator] is asked with the pre-bolus moved out of [iobUnits].
  double suggestion(
    double Function(double iobUnits) calculator,
    double iobUnits, {
    DateTime? now,
  }) {
    final credit = activeUnits(now: now);
    return max(0, calculator(iobUnits - credit) - credit);
  }

  /// The carb-free entry, now counted as part of [meal]'s dose.
  Meal? linkedTo(Meal meal) => entry?.copyWith(splitOf: meal.logKey);
}

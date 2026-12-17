import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../nutrition/meal/meal.dart';
import 'pre_bolus_settings.dart';

/// When somebody ate and how much, all the routines need of a [Meal].
typedef EatenMeal = ({DateTime time, double carbs});

/// When the user ate, over a longer time than the meal log keeps.
///
/// The meal log (`MealStore`) holds a fixed number of entries, about two weeks.
/// [extendedWith] carries what falls out of it along, as time and carbs only.
class EatingLog {
  const EatingLog._(this._eaten, this.since, this._until);

  const EatingLog.empty() : this._(const [], null, null);

  /// What [meals] alone say.
  factory EatingLog.of(List<Meal> meals) =>
      const EatingLog.empty().extendedWith(meals);

  factory EatingLog.fromJson(Map<String, dynamic> json) => EatingLog._(
    [
      for (final pair in (json['eaten'] as List).cast<List<dynamic>>())
        (time: _moment(pair[0] as int), carbs: (pair[1] as num).toDouble()),
    ],
    _moment(json['since'] as int),
    _moment(json['until'] as int),
  );

  final List<EatenMeal> _eaten;

  /// Before this a missing meal means nothing. Null while nothing is known.
  final DateTime? since;

  /// The newest logged entry this has seen.
  final DateTime? _until;

  /// Carbs that count as having eaten at all.
  static const double anyCarbs = 10;

  /// Carbs that make a meal worth a pre-bolus.
  static const double mealCarbs = 20;

  /// A meal this recent means the user is eating already.
  static const Duration recent = Duration(minutes: 60);

  /// Meals closer together than this are one, so a dessert is no meal start.
  static const Duration startGap = Duration(minutes: 90);

  /// This log brought up to date with [meals], which win for the time they
  /// cover, so an edited or deleted meal is right here too.
  ///
  /// When the two do not meet, meals in between are missing, and those days
  /// would read as days without eating. Then only [meals] count.
  EatingLog extendedWith(List<Meal> meals) {
    if (meals.isEmpty) {
      return this;
    }
    final logged = [...meals]
      ..sort((first, second) => first.time.compareTo(second.time));
    final from = logged.first.time;
    final meets = _until != null && !from.isAfter(_until);
    final older = meets
        ? _eaten.where((meal) => meal.time.isBefore(from))
        : const <EatenMeal>[];
    final start = meets && since!.isBefore(from) ? since! : from;
    return EatingLog._(
      [
        ...older,
        for (final meal in logged)
          if (meal.carbs >= anyCarbs) (time: meal.time, carbs: meal.carbs),
      ],
      start,
      logged.last.time,
    );
  }

  /// This log without what is older than the longest window at [now].
  EatingLog prunedAt(DateTime now) {
    final oldest = now.subtract(PreBolusSettings.longestWindow);
    final start = since;
    if (start == null || !start.isBefore(oldest)) {
      return this;
    }
    return EatingLog._(
      _eaten.where((meal) => !meal.time.isBefore(oldest)).toList(),
      oldest,
      _until,
    );
  }

  /// The first meal of each sitting.
  List<EatenMeal> get starts {
    final meals = _eaten.where((meal) => meal.carbs >= mealCarbs).toList();
    return [
      for (var index = 0; index < meals.length; index++)
        if (index == 0 ||
            meals[index].time.difference(meals[index - 1].time) > startGap)
          meals[index],
    ];
  }

  bool ateBefore(DateTime moment) => _eaten.any(
    (meal) =>
        !meal.time.isAfter(moment) && moment.difference(meal.time) < recent,
  );

  bool mealWithin(DateTime moment, Duration window) => _eaten.any(
    (meal) =>
        meal.carbs >= mealCarbs &&
        meal.time.isAfter(moment) &&
        meal.time.difference(moment) <= window,
  );

  Map<String, dynamic> toJson() => {
    'eaten': [
      for (final meal in _eaten) [meal.time.millisecondsSinceEpoch, meal.carbs],
    ],
    'since': since!.millisecondsSinceEpoch,
    'until': _until!.millisecondsSinceEpoch,
  };

  static DateTime _moment(int millis) =>
      DateTime.fromMillisecondsSinceEpoch(millis);
}

/// The [EatingLog], kept on this device only.
class EatingLogStore {
  const EatingLogStore();

  static const _key = 'injection.eating_log';

  FlutterSecureStorage get _storage => const FlutterSecureStorage();

  /// Empty when nothing was stored or it cannot be read: the meal log fills it
  /// again as far as it reaches.
  Future<EatingLog> load() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) {
      return const EatingLog.empty();
    }
    try {
      return EatingLog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return const EatingLog.empty();
    }
  }

  Future<void> save(EatingLog log) async {
    if (log.since != null) {
      await _storage.write(key: _key, value: jsonEncode(log.toJson()));
    }
  }
}

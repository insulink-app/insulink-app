import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The wait between a given meal bolus and the first bite
/// (`docs/EAT_TIMER.md`).
class EatTimer {
  const EatTimer({required this.eatAt, this.announced = false, this.mealKey});

  final DateTime eatAt;

  /// The [Meal.logKey] of the meal waited for, so the overview can open it.
  /// Null in a record written before the key was kept.
  final int? mealKey;

  /// Whether the user was already told to eat, by the notification or because
  /// there was nothing to wait for.
  final bool announced;

  /// How long "eat now" stays up before it is old news.
  static const Duration openFor = Duration(minutes: 15);

  bool isOver(DateTime now) => now.difference(eatAt) > openFor;

  bool isWaiting(DateTime now) => !announced && now.isBefore(eatAt);

  /// Whole minutes left, rounded up, so it never reads 0 while waiting.
  int minutesLeft(DateTime now) =>
      (eatAt.difference(now).inSeconds / Duration.secondsPerMinute).ceil();

  /// The wait ended at [now], which is earlier than planned after a drop.
  EatTimer announcedAt(DateTime now) => EatTimer(
    eatAt: now.isBefore(eatAt) ? now : eatAt,
    announced: true,
    mealKey: mealKey,
  );

  String encode() => jsonEncode({
    'eat_at': eatAt.millisecondsSinceEpoch,
    'announced': announced,
    'meal_key': ?mealKey,
  });

  /// Null when [raw] is absent or malformed.
  static EatTimer? parse(String? raw) {
    if (raw == null) {
      return null;
    }
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return EatTimer(
        eatAt: DateTime.fromMillisecondsSinceEpoch(json['eat_at'] as int),
        announced: json['announced'] as bool? ?? false,
        mealKey: json['meal_key'] as int?,
      );
    } on Object {
      return null;
    }
  }
}

/// The one running timer, shared across isolates through secure storage.
class EatTimerStore {
  const EatTimerStore();

  static const _key = 'injection.eat_timer';

  FlutterSecureStorage get _storage => const FlutterSecureStorage();

  Future<EatTimer?> load() async =>
      EatTimer.parse(await _storage.read(key: _key));

  Future<void> save(EatTimer timer) =>
      _storage.write(key: _key, value: timer.encode());

  Future<void> clear() => _storage.delete(key: _key);
}

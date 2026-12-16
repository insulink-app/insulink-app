import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/meal_clip.dart';

void main() {
  List<Uint8List> stills(int count) => [
    for (var index = 0; index < count; index++) Uint8List(100)..[0] = index,
  ];

  test('stills within the budget stay as they are', () {
    expect(const MealStillBudget(bytes: 1000).fit(stills(10)), hasLength(10));
  });

  test('too many bytes drop every second still across the hold', () {
    final kept = const MealStillBudget(bytes: 400).fit(stills(10));
    expect([for (final still in kept) still[0]], [0, 4, 8]);
  });

  test('one still is never dropped', () {
    expect(const MealStillBudget(bytes: 10).fit(stills(1)), hasLength(1));
  });
}

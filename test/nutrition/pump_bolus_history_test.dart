import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/stats/pump_bolus_history.dart';

void main() {
  final noon = DateTime(2024, 3, 4, 12);

  Meal meal(DateTime time, double bolus) => Meal(
    time: time,
    carbs: 40,
    glucoseMgdl: 120,
    bolus: bolus,
    entries: const [],
  );

  Map<String, dynamic> delivery(
    DateTime at,
    double units, {
    String kind = 'bolus',
    bool confirmed = true,
  }) => {
    'at': at.millisecondsSinceEpoch,
    'kind': kind,
    'source': 'app',
    'units': units,
    'confirmed': confirmed,
  };

  PumpBolusHistory history(List<Map<String, dynamic>> deliveries) =>
      PumpBolusHistory.fromBody({'success': true, 'deliveries': deliveries});

  test('a bolus no meal carries is listed', () {
    final account = history([delivery(noon, 3.5)]);
    expect(account.uncoveredBy([]).single.units, 3.5);
  });

  test('a bolus its meal carries is counted once', () {
    final account = history([
      delivery(noon.add(const Duration(minutes: 2)), 3.5),
    ]);
    expect(account.uncoveredBy([meal(noon, 3.5)]), isEmpty);
  });

  test('a meal moved a little after its dose still carries it', () {
    final account = history([delivery(noon, 2)]);
    final moved = meal(noon.add(const Duration(minutes: 5)), 2);
    expect(account.uncoveredBy([moved]), isEmpty);
  });

  test('a meal with other units or far away does not carry it', () {
    final account = history([delivery(noon, 2)]);
    final meals = [
      meal(noon, 2.5),
      meal(noon.subtract(const Duration(minutes: 30)), 2),
    ];
    expect(account.uncoveredBy(meals), hasLength(1));
  });

  test('only confirmed boluses count, whatever kinds the api sends', () {
    final account = history([
      delivery(noon, 1, confirmed: false),
      delivery(noon, 0.1, kind: 'microBolus'),
      delivery(noon, 2.6, kind: 'prime'),
      delivery(noon, 4),
    ]);
    expect(account.boluses.single.units, 4);
  });

  test('a failed read holds no boluses', () {
    expect(PumpBolusHistory.fromBody(null).boluses, isEmpty);
    expect(PumpBolusHistory.fromBody({'success': false}).boluses, isEmpty);
  });
}

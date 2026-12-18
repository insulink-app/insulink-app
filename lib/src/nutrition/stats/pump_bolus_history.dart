import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/pump/pod_store.dart';
import 'package:insulink/src/request/request.dart';
import 'package:insulink/src/request/response_json.dart';

/// The pump boluses the account holds, for the bolus history.
///
/// The bolus history reads the meal log, and the meal log can be shorter than
/// the pump's: an older build's full replace sync deleted meals the account
/// still has the pod deliveries for. Those boluses are added from here, each
/// one only when no meal carries it, so a dose with a meal entry is counted
/// once. Read when the page opens, never stored on the phone.
class PumpBolusHistory {
  const PumpBolusHistory([this.boluses = const []]);

  /// How far apart a meal and its pump dose may lie: the window the api's
  /// `MealCopies` matches a meal to its delivery with.
  static const coverWindow = Duration(minutes: 10);
  static const _unitTolerance = 0.001;

  /// The confirmed pump boluses, oldest first.
  final List<PodDelivery> boluses;

  /// Reads the account's boluses. An unreachable account, or an api that does
  /// not know the `kind` filter, still works: the first reads as no boluses,
  /// the second answers with every kind and the reply is filtered here.
  static Future<PumpBolusHistory> load() async {
    try {
      final response = await Request.get(
        url: '/insulin/delivery/find/?kind=bolus',
      ).send(null);
      return PumpBolusHistory.fromBody(response.jsonObject);
    } catch (_) {
      return const PumpBolusHistory();
    }
  }

  /// The confirmed boluses of a `find` reply; nothing for a failed one.
  factory PumpBolusHistory.fromBody(Map<String, dynamic>? body) {
    if (body == null || body['success'] != true) {
      return const PumpBolusHistory();
    }
    final entries = (body['deliveries'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .where(_isConfirmedBolus);
    return PumpBolusHistory([
      for (final entry in entries) PodDelivery.fromJson(entry),
    ]);
  }

  static bool _isConfirmedBolus(Map<String, dynamic> entry) =>
      entry['kind'] == PodDeliveryKind.bolus.name &&
      entry['confirmed'] != false;

  /// The boluses no meal in [meals] carries.
  List<PodDelivery> uncoveredBy(List<Meal> meals) => [
    for (final bolus in boluses)
      if (!meals.any((meal) => _covers(meal, bolus))) bolus,
  ];

  /// Whether [meal] records [bolus]: the same units, logged within
  /// [coverWindow] of it. Either side of it, since a meal's time can be
  /// edited a little after the dose went in.
  bool _covers(Meal meal, PodDelivery bolus) =>
      (meal.bolus - bolus.units).abs() < _unitTolerance &&
      meal.time.difference(bolus.at).abs() <= coverWindow;
}

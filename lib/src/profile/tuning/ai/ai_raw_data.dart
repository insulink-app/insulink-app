import 'package:insulink/src/profile/tuning/tuning_sources.dart';

/// Every glucose reading and meal of the stored history, compact enough for
/// the request. The last [detailWindow] goes out on a five-minute grid from
/// `detail_start_local`, anything older as hourly means from `start_local`,
/// because ninety days on the fine grid would triple the body for detail the
/// model only needs where it describes the person now. A slot without a reading
/// is null. Each meal carries its minute offset from `start_local`,
/// carbohydrates and bolus. Times are local, so the model can tell the hour of
/// day without a time zone. No meal names leave the phone.
class AiRawData {
  const AiRawData(this.sources);

  final TuningSources sources;

  static const stepMinutes = 5;
  static const detailWindow = Duration(days: 30);

  DateTime get _detailFrom {
    final cut = sources.now.subtract(detailWindow);
    return cut.isAfter(sources.from) ? cut : sources.from;
  }

  Map<String, Object> toJson() {
    final from = sources.from;
    final detailFrom = _detailFrom;
    return {
      'start_local': from.toIso8601String(),
      'hourly_mgdl': _means(
        _minuteOf(from),
        _minuteOf(detailFrom),
        Duration.minutesPerHour,
      ),
      'detail_start_local': detailFrom.toIso8601String(),
      'glucose_step_min': stepMinutes,
      'glucose_mgdl': _means(
        _minuteOf(detailFrom),
        _minuteOf(sources.now) + 1,
        stepMinutes,
      ),
      'meals': _meals(from),
    };
  }

  int _minuteOf(DateTime moment) =>
      moment.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;

  /// The rounded mean of the readings in each [step]-minute slot from epoch
  /// minute [startMinute] up to [endMinute] (exclusive), null for a slot
  /// without one.
  List<int?> _means(int startMinute, int endMinute, int step) {
    final count = (endMinute - startMinute + step - 1) ~/ step;
    final sums = List<int>.filled(count, 0);
    final readings = List<int>.filled(count, 0);
    for (final entry in sources.archive.entries) {
      if (entry.key >= startMinute && entry.key < endMinute) {
        sums[(entry.key - startMinute) ~/ step] += entry.value;
        readings[(entry.key - startMinute) ~/ step]++;
      }
    }
    return [
      for (var slot = 0; slot < count; slot++)
        readings[slot] == 0 ? null : (sums[slot] / readings[slot]).round(),
    ];
  }

  List<Map<String, Object>> _meals(DateTime from) => [
    for (final meal in sources.meals)
      if (!meal.time.isBefore(from))
        {
          'minute': meal.time.difference(from).inMinutes,
          'carbs_g': meal.carbs,
          'bolus_u': meal.bolus,
        },
  ];
}

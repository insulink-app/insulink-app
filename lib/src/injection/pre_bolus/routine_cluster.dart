import 'eating_log.dart';
import '../../place/geo_place.dart';
import 'meal_routine.dart';

/// One meal start, where the user was when its offer would have come, and
/// when they got up that day, if the pulse tells.
class RoutineSample {
  const RoutineSample(this.meal, this.place, {this.wake});

  final EatenMeal meal;
  final GeoPlace place;
  final DateTime? wake;

  /// A meal later than this after getting up is not counted from it.
  static const Duration maxAfterWake = Duration(hours: 4);

  int get minute => meal.time.hour * 60 + meal.time.minute;

  /// Minutes from getting up to the meal, or null without a wake-up or when
  /// the meal came before it or more than [maxAfterWake] after it.
  int? get afterWake {
    final gotUp = wake;
    if (gotUp == null || gotUp.isAfter(meal.time)) {
      return null;
    }
    final minutes = meal.time.difference(gotUp).inMinutes;
    return minutes > maxAfterWake.inMinutes ? null : minutes;
  }

  int? get wakeMinute =>
      afterWake == null ? null : wake!.hour * 60 + wake!.minute;
}

/// What a routine's time is counted from.
enum RoutineAnchor {
  clock,
  wakeUp;

  /// Where [sample] lies on this anchor, null when it has no place on it.
  int? positionOf(RoutineSample sample) => switch (this) {
    RoutineAnchor.clock => sample.minute,
    RoutineAnchor.wakeUp => sample.afterWake,
  };
}

/// Meal starts that lie close together on one [anchor]: the candidate for a
/// routine.
class RoutineCluster {
  const RoutineCluster(this.anchor, this.members);

  final RoutineAnchor anchor;
  final List<RoutineSample> members;

  /// How far a meal may lie from the one a cluster is built around.
  static const int slotMinutes = 30;

  /// The mean distance of the members from their median, in minutes.
  double get spread {
    final positions = members.map(_position).toList();
    final middle = _median(positions);
    return positions
            .map((position) => (position - middle).abs())
            .reduce((sum, next) => sum + next) /
        positions.length;
  }

  /// Usual time and size are the medians. One that follows the wake-up keeps
  /// the earliest and latest wake-up it was seen after.
  MealRoutine routineAt(GeoPlace place) => MealRoutine(
    minuteOfDay: _median(members.map((sample) => sample.minute)).round(),
    carbs: _median(members.map((sample) => sample.meal.carbs)),
    place: place,
    afterWakeMinutes: anchor == RoutineAnchor.wakeUp
        ? _median(members.map(_position)).round()
        : null,
    wakeSpan: anchor == RoutineAnchor.wakeUp ? _wakeSpan() : null,
  );

  ({int from, int to}) _wakeSpan() {
    final minutes = [for (final sample in members) sample.wakeMinute!]..sort();
    return (from: minutes.first, to: minutes.last);
  }

  int _position(RoutineSample sample) => anchor.positionOf(sample)!;

  double _median(Iterable<num> values) {
    final sorted = values.toList()..sort();
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle].toDouble()
        : (sorted[middle - 1] + sorted[middle]) / 2;
  }
}

/// Picks the next routine candidate out of the meals not yet used.
class RoutineClusterSearch {
  const RoutineClusterSearch(this.open);

  final List<RoutineSample> open;

  /// The biggest cluster on either anchor. Getting up wins only with more
  /// meals, or as many lying closer together: the clock needs no band.
  RoutineCluster get biggest {
    final byClock = _biggestOn(RoutineAnchor.clock);
    final byWake = _biggestOn(RoutineAnchor.wakeUp);
    final wakeWins =
        byWake.members.length > byClock.members.length ||
        (byWake.members.length == byClock.members.length &&
            byWake.spread < byClock.spread);
    return wakeWins ? byWake : byClock;
  }

  RoutineCluster _biggestOn(RoutineAnchor anchor) {
    final placed = [
      for (final sample in open)
        if (anchor.positionOf(sample) != null) sample,
    ];
    if (placed.isEmpty) {
      return RoutineCluster(anchor, const []);
    }
    return placed
        .map((center) => _around(anchor, center, placed))
        .reduce(
          (best, next) =>
              next.members.length > best.members.length ? next : best,
        );
  }

  RoutineCluster _around(
    RoutineAnchor anchor,
    RoutineSample center,
    List<RoutineSample> placed,
  ) {
    final middle = anchor.positionOf(center)!;
    return RoutineCluster(anchor, [
      for (final sample in placed)
        if ((anchor.positionOf(sample)! - middle).abs() <=
            RoutineCluster.slotMinutes)
          sample,
    ]);
  }
}

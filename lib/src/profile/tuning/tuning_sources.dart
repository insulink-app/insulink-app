import 'dart:collection';

import 'package:flutter/widgets.dart';
import 'package:insulink/src/cgm/cgm_controller.dart';
import 'package:insulink/src/cgm/cgm_store.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';
import 'package:insulink/src/profile/tuning/tuning_glucose.dart';
import 'package:insulink/src/pump/pod_controller.dart';
import 'package:insulink/src/pump/pod_store.dart';
import 'package:provider/provider.dart';

/// Everything both suggestions read, gathered once.
///
/// The same three sources whichever isolate asks: the stored glucose archive,
/// the meal log, and the durable record of what the automation added. The
/// suggestion cards fill it from the providers, the weekly check in the service
/// isolate from the stores those providers sit on, so both compute the same
/// answer.
class TuningSources {
  const TuningSources({
    required this.archive,
    required this.meals,
    required this.automationExcessAt,
    required this.now,
  });

  /// From the providers above [context], over everything the archive keeps
  /// ([CgmStore.archiveRetention]).
  factory TuningSources.of(BuildContext context) => TuningSources(
    archive: context.read<CgmController>().archiveSince(
      CgmStore.archiveRetention,
    ),
    meals: context.read<MealState>().meals,
    automationExcessAt: context
        .read<PodController>()
        .store
        .automationExcessInHour,
    now: DateTime.now(),
  );

  /// Glucose keyed by epoch minute.
  final SplayTreeMap<int, int> archive;
  final List<Meal> meals;

  /// From the durable record, not the loop journal and not the pod's own
  /// ledger. The journal keeps one day; the ledger dies with the pod, and a pod
  /// lives eighty hours, so anything resting on it was empty the morning after
  /// a pod change.
  final double Function(DateTime hour) automationExcessAt;
  final DateTime now;

  /// The first stored reading: all the history there is, without padding a
  /// short one with empty days. [now] when nothing is stored.
  DateTime get from {
    if (archive.isEmpty) {
      return now;
    }
    return DateTime.fromMillisecondsSinceEpoch(
      archive.firstKey()! * Duration.millisecondsPerMinute,
    );
  }

  /// Whole days between [from] and [now], for naming what was read.
  int get days => now.difference(from).inDays;

  /// Through [TuningGlucose], NOT a direct lookup: the archive is keyed by the
  /// minute a reading happened, and asking for an exact hour boundary or dose
  /// time misses four times out of five.
  int? Function(DateTime moment) get glucoseAt => TuningGlucose(archive).at;

  /// A copy that can go to a background isolate: the pod store behind
  /// [automationExcessAt] cannot, so the record is read for every hour of the
  /// window here and looked up from that map there.
  TuningSources detached() {
    final excessByHour = <int, double>{};
    for (
      var hour = _hourOf(from);
      !hour.isAfter(now);
      hour = hour.add(const Duration(hours: 1))
    ) {
      excessByHour[hour.millisecondsSinceEpoch] = automationExcessAt(hour);
    }
    return TuningSources(
      archive: SplayTreeMap.of(archive),
      meals: List.of(meals),
      automationExcessAt: (moment) =>
          excessByHour[_hourOf(moment).millisecondsSinceEpoch] ?? 0,
      now: now,
    );
  }
}

DateTime _hourOf(DateTime moment) =>
    DateTime(moment.year, moment.month, moment.day, moment.hour);

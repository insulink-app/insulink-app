import 'dart:isolate';

import '../../nutrition/meal/meal_store.dart';
import 'eating_log.dart';
import '../../place/geo_place.dart';
import '../../place/named_place.dart';
import 'meal_routine.dart';
import 'meal_routine_finder.dart';
import '../../place/place_history.dart';
import '../../place/place_history_source.dart';
import 'pre_bolus_settings.dart';
import 'switched_off_routines.dart';
import 'wake_up_source.dart';
import 'wake_ups.dart';

/// The routines as the settings page shows them, each with the weekdays it
/// holds on.
///
/// Read with the same finder the offer uses, off the stored histories plus what
/// the logs hold by now. Nothing is written: the service isolate owns the
/// histories (`RoutineSource`), and two writers would lose one another's days.
///
/// The search itself runs in an isolate of its own: over half a year it takes
/// seconds, and the page reloads on every step of a setting
/// (`docs/PERFORMANCE.md`).
class RoutineOverview {
  const RoutineOverview({
    required this.routines,
    required this.lead,
    this.named = const NamedPlaces([]),
    this.home,
    this.since,
    this.switchedOff = const SwitchedOffRoutines.none(),
    this.enabled = true,
    this.hasLocation = true,
  });

  /// What is shown while the feature is switched off.
  const RoutineOverview.off()
    : this(routines: const [], lead: Duration.zero, enabled: false);

  /// In the order of the day.
  final List<MealRoutine> routines;

  /// How long before each the offer comes.
  final Duration lead;

  final NamedPlaces named;

  /// Where the user sleeps, which is what other places are named from.
  final GeoPlace? home;

  /// The first day both histories cover, inside the window.
  final DateTime? since;

  /// The routines that bring no offer, shown dimmed.
  final SwitchedOffRoutines switchedOff;
  final bool enabled;

  /// Whether a fix came in recently. Without one no routine can be found.
  final bool hasLocation;

  static const Duration _fixExpected = Duration(days: 1);

  static Future<RoutineOverview> load(DateTime now) async {
    if (!await PreBolusSettings.enabled.load()) {
      return const RoutineOverview.off();
    }
    final named = await const NamedPlaceStore().load();
    final meals = await const MealStore().loadMeals();
    final window = Duration(
      days: 7 * await PreBolusSettings.windowWeeks.load(),
    );
    final places = (await const PlaceHistorySource().read(now)).namedBy(named);
    final eating = (await const EatingLogStore().load()).extendedWith(meals);
    final wakeUps = await WakeUpSource().history(window: window, now: now);
    final lead = Duration(minutes: await PreBolusSettings.leadMinutes.load());
    final switchedOff = await SwitchedOffRoutines.load();
    return Isolate.run(
      () => RoutineOverview.from(
        places: places,
        named: named,
        eating: eating,
        wakeUps: wakeUps,
        lead: lead,
        window: window,
        now: now,
        switchedOff: switchedOff,
      ),
    );
  }

  factory RoutineOverview.from({
    required PlaceHistory places,
    required EatingLog eating,
    required Duration lead,
    required Duration window,
    required DateTime now,
    NamedPlaces named = const NamedPlaces([]),
    WakeUps wakeUps = const WakeUps.none(),
    SwitchedOffRoutines switchedOff = const SwitchedOffRoutines.none(),
  }) {
    List<MealRoutine> find({required bool away}) => MealRoutineFinder(
      places: places,
      eating: eating,
      wakeUps: wakeUps,
      lead: lead,
      window: window,
      now: now,
      away: away,
    ).find();
    final newest = places.stays.lastOrNull?.toMs ?? 0;
    return RoutineOverview(
      routines: _joined([...find(away: true), ...find(away: false)]),
      lead: lead,
      named: named,
      home: places.home,
      switchedOff: switchedOff,
      since: _coveredSince(places, eating, now.subtract(window)),
      hasLocation:
          now.millisecondsSinceEpoch - newest < _fixExpected.inMilliseconds,
    );
  }

  /// One row per meal: one that holds on away days and at home alike is the
  /// same meal, on the weekdays of both.
  static List<MealRoutine> _joined(List<MealRoutine> found) {
    final joined = <MealRoutine>[];
    for (final routine in found) {
      final index = joined.indexWhere(routine.isSameMealAs);
      if (index < 0) {
        joined.add(routine);
      } else {
        joined[index] = joined[index].joinedWith(routine);
      }
    }
    return joined..sort((one, other) => one.minuteOfDay - other.minuteOfDay);
  }

  static DateTime? _coveredSince(
    PlaceHistory places,
    EatingLog eating,
    DateTime windowStart,
  ) {
    final eatingSince = eating.since;
    if (eatingSince == null || places.stays.isEmpty) {
      return null;
    }
    final placesSince = DateTime.fromMillisecondsSinceEpoch(
      places.stays.first.fromMs,
    );
    return [
      eatingSince,
      placesSince,
      windowStart,
    ].reduce((latest, next) => next.isAfter(latest) ? next : latest);
  }
}

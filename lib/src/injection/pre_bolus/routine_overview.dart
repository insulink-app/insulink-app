import '../../nutrition/meal/meal_store.dart';
import 'eating_log.dart';
import '../../place/geo_place.dart';
import '../../place/named_place.dart';
import 'meal_routine.dart';
import 'meal_routine_finder.dart';
import '../../place/place_history.dart';
import '../../place/place_history_source.dart';
import 'pre_bolus_settings.dart';
import 'wake_up_source.dart';
import 'wake_ups.dart';

/// The routines as the settings page shows them, for both kinds of day.
///
/// Read with the same finder the offer uses, off the stored histories plus what
/// the logs hold by now. Nothing is written: the service isolate owns the
/// histories (`RoutineSource`), and two writers would lose one another's days.
class RoutineOverview {
  const RoutineOverview({
    required this.weekday,
    required this.weekend,
    required this.lead,
    this.named = const NamedPlaces([]),
    this.home,
    this.since,
    this.enabled = true,
    this.hasLocation = true,
  });

  /// What is shown while the feature is switched off.
  const RoutineOverview.off()
    : this(
        weekday: const [],
        weekend: const [],
        lead: Duration.zero,
        enabled: false,
      );

  /// In the order of the day.
  final List<MealRoutine> weekday;
  final List<MealRoutine> weekend;

  /// How long before each the offer comes.
  final Duration lead;

  final NamedPlaces named;

  /// Where the user sleeps, which is what other places are named from.
  final GeoPlace? home;

  /// The first day both histories cover, inside the window.
  final DateTime? since;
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
    return RoutineOverview.from(
      places: (await const PlaceHistorySource().read(now)).namedBy(named),
      named: named,
      eating: (await const EatingLogStore().load()).extendedWith(meals),
      wakeUps: await WakeUpSource().history(window: window, now: now),
      lead: Duration(minutes: await PreBolusSettings.leadMinutes.load()),
      window: window,
      now: now,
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
  }) {
    List<MealRoutine> find({required bool weekend}) => MealRoutineFinder(
      places: places,
      eating: eating,
      wakeUps: wakeUps,
      lead: lead,
      window: window,
      now: now,
      weekend: weekend,
    ).find()..sort((one, other) => one.minuteOfDay - other.minuteOfDay);
    final newest = places.stays.lastOrNull?.toMs ?? 0;
    return RoutineOverview(
      weekday: find(weekend: false),
      weekend: find(weekend: true),
      lead: lead,
      named: named,
      home: places.home,
      since: _coveredSince(places, eating, now.subtract(window)),
      hasLocation:
          now.millisecondsSinceEpoch - newest < _fixExpected.inMilliseconds,
    );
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

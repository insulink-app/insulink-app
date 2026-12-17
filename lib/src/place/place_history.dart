import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../sport/training/cardio_models.dart';
import 'geo_place.dart';
import 'named_place.dart';

/// A stretch of time around one place, from its first fix to its last. [place]
/// is the middle of its [fixes], not the first of them: that one is the doorstep
/// at best, and two arrivals from opposite sides would be two places.
class PlaceStay {
  const PlaceStay(this.place, this.fromMs, this.toMs, {this.fixes = 1});

  PlaceStay.fromJson(List<dynamic> json)
    : this(
        GeoPlace((json[0] as num).toDouble(), (json[1] as num).toDouble()),
        json[2] as int,
        json[3] as int,
        fixes: json.length > 4 ? json[4] as int : 1,
      );

  final GeoPlace place;
  final int fromMs;
  final int toMs;
  final int fixes;

  /// How far [momentMs] lies outside this stay, zero inside it.
  int distanceMs(int momentMs) {
    if (momentMs < fromMs) {
      return fromMs - momentMs;
    }
    return momentMs > toMs ? momentMs - toMs : 0;
  }

  bool lasts(Duration span) => toMs - fromMs >= span.inMilliseconds;

  /// How much of the [span] after [start] this stay covers.
  int overlapMs(DateTime start, Duration span) {
    final from = max(fromMs, start.millisecondsSinceEpoch);
    final to = min(toMs, start.add(span).millisecondsSinceEpoch);
    return max(0, to - from);
  }

  PlaceStay withFix(GeoPlace fix, int atMs) {
    double middle(double known, double added) =>
        known + (added - known) / (fixes + 1);
    return PlaceStay(
      GeoPlace(
        middle(place.latitude, fix.latitude),
        middle(place.longitude, fix.longitude),
      ),
      fromMs,
      atMs,
      fixes: fixes + 1,
    );
  }

  PlaceStay at(GeoPlace resolved) =>
      PlaceStay(resolved, fromMs, toMs, fixes: fixes);

  /// Coordinates to five decimals, about a metre.
  List<num> toJson() => [
    _rounded(place.latitude),
    _rounded(place.longitude),
    fromMs,
    toMs,
    fixes,
  ];

  double _rounded(double degrees) => double.parse(degrees.toStringAsFixed(5));
}

/// Where the user was over the past [kept], as stays in time order.
///
/// The background location log (`SportStore.loadLocationLog`) holds a fixed
/// number of fixes, which a few active days use up. Folded into stays, months
/// take a fraction of that, so the routines can ask not only where the meals
/// were but on which days the user was there and did NOT eat.
class PlaceHistory {
  const PlaceHistory(this.stays);

  final List<PlaceStay> stays;

  /// Half a year, as far as the meal routines can look back.
  static const Duration kept = Duration(days: 26 * 7 + 1);

  /// A fix further than this from the asked moment says nothing about it.
  static const Duration tolerance = Duration(minutes: 15);

  /// A stay this long is a visit, not passing by.
  static const Duration visit = Duration(minutes: 30);

  /// Past this age a way somewhere is thinned to one point per [_thinned].
  static const Duration _detailed = Duration(days: 2);
  static const Duration _thinned = Duration(minutes: 10);

  /// From midnight until then most people are where they live.
  static const Duration _nightEnd = Duration(hours: 5);

  /// The place closest in time to [moment], or null when nothing is known
  /// within [tolerance] of it.
  GeoPlace? placeAt(DateTime moment) {
    final target = moment.millisecondsSinceEpoch;
    PlaceStay? best;
    for (final stay in stays) {
      if (best == null || stay.distanceMs(target) < best.distanceMs(target)) {
        best = stay;
      }
    }
    if (best == null || best.distanceMs(target) > tolerance.inMilliseconds) {
      return null;
    }
    return best.place;
  }

  /// The days the user spent a while at [place], oldest first.
  List<DateTime> daysAt(GeoPlace place) {
    final days = <DateTime>{
      for (final stay in stays)
        if (stay.lasts(visit) && stay.place.isNear(place)) ..._daysOf(stay),
    };
    return days.toList()..sort();
  }

  /// Where the user spends most of their nights, or null when none is known.
  GeoPlace? get home {
    final nights = <GeoPlace, int>{};
    for (final stay in stays) {
      final asleep = _daysOf(
        stay,
      ).fold(0, (sum, day) => sum + stay.overlapMs(day, _nightEnd));
      if (asleep > 0) {
        final known = nights.keys.where(stay.place.isNear).firstOrNull;
        nights.update(
          known ?? stay.place,
          (sum) => sum + asleep,
          ifAbsent: () => asleep,
        );
      }
    }
    return nights.entries
        .fold<MapEntry<GeoPlace, int>?>(
          null,
          (best, next) => best == null || next.value > best.value ? next : best,
        )
        ?.key;
  }

  /// Every day [stay] touches: a night at home belongs to both.
  Iterable<DateTime> _daysOf(PlaceStay stay) sync* {
    final end = DateTime.fromMillisecondsSinceEpoch(stay.toMs);
    final start = DateTime.fromMillisecondsSinceEpoch(stay.fromMs);
    var day = DateTime(start.year, start.month, start.day);
    while (!day.isAfter(end)) {
      yield day;
      day = DateTime(day.year, day.month, day.day + 1);
    }
  }

  /// This history with every stay inside one of [named] moved onto it, so that
  /// place's own border decides what belongs to it.
  PlaceHistory namedBy(NamedPlaces named) => PlaceHistory([
    for (final stay in stays) stay.at(named.resolve(stay.place)),
  ]);

  /// This history with what [older] knows about the time before it.
  PlaceHistory precededBy(PlaceHistory older) {
    final start = stays.firstOrNull?.fromMs;
    return PlaceHistory([
      for (final stay in older.stays)
        if (start == null || stay.toMs < start) stay,
      ...stays,
    ]);
  }

  /// This history with the fixes of [log] it has not seen yet, thinned, and
  /// without what is older than [kept] at [now].
  PlaceHistory extendedWith(List<TrackPoint> log, {required DateTime now}) {
    final oldest = now.subtract(kept).millisecondsSinceEpoch;
    final extended = [...stays];
    final seenUntil = stays.lastOrNull?.toMs ?? 0;
    for (final fix in log.where((fix) => fix.tMs > seenUntil)) {
      _append(extended, fix);
    }
    return PlaceHistory(
      _thin(extended.where((stay) => stay.toMs >= oldest), now),
    );
  }

  List<PlaceStay> _thin(Iterable<PlaceStay> extended, DateTime now) {
    final detailedFrom = now.subtract(_detailed).millisecondsSinceEpoch;
    final kept = <PlaceStay>[];
    for (final stay in extended) {
      final passing =
          stay.toMs < detailedFrom &&
          !stay.lasts(_thinned) &&
          kept.isNotEmpty &&
          kept.last.distanceMs(stay.fromMs) < _thinned.inMilliseconds;
      if (!passing) {
        kept.add(stay);
      }
    }
    return kept;
  }

  /// A gap is bridged only as far as [placeAt] would reach from both sides.
  void _append(List<PlaceStay> extended, TrackPoint fix) {
    final place = GeoPlace(fix.lat, fix.lng);
    final last = extended.lastOrNull;
    if (last != null &&
        last.distanceMs(fix.tMs) <= tolerance.inMilliseconds * 2 &&
        last.place.isNear(place)) {
      extended.last = last.withFix(place, fix.tMs);
      return;
    }
    extended.add(PlaceStay(place, fix.tMs, fix.tMs));
  }
}

/// The [PlaceHistory], kept on this device only.
class PlaceHistoryStore {
  const PlaceHistoryStore();

  static const _key = 'injection.place_history';
  static const _backfilledKey = 'place.history_backfilled';

  FlutterSecureStorage get _storage => const FlutterSecureStorage();

  /// Empty when nothing was stored or it cannot be read: the location log
  /// fills it again.
  Future<PlaceHistory> load() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) {
      return const PlaceHistory([]);
    }
    try {
      final stays = (jsonDecode(raw) as List).cast<List<dynamic>>();
      return PlaceHistory(stays.map(PlaceStay.fromJson).toList());
    } on Object {
      return const PlaceHistory([]);
    }
  }

  /// Whether the account's older fixes are already in there
  /// ([PlaceHistorySource]).
  Future<bool> isBackfilled() async =>
      await _storage.read(key: _backfilledKey) == 'true';

  Future<void> markBackfilled() =>
      _storage.write(key: _backfilledKey, value: 'true');

  Future<void> save(PlaceHistory history) => _storage.write(
    key: _key,
    value: jsonEncode([for (final stay in history.stays) stay.toJson()]),
  );
}

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../sport/training/cardio_models.dart';
import 'meal_place.dart';

/// A stretch of time around one place, from its first fix to its last.
class PlaceStay {
  const PlaceStay(this.place, this.fromMs, this.toMs);

  PlaceStay.fromJson(List<dynamic> json)
    : this(
        MealPlace((json[0] as num).toDouble(), (json[1] as num).toDouble()),
        json[2] as int,
        json[3] as int,
      );

  final MealPlace place;
  final int fromMs;
  final int toMs;

  /// How far [momentMs] lies outside this stay, zero inside it.
  int distanceMs(int momentMs) {
    if (momentMs < fromMs) {
      return fromMs - momentMs;
    }
    return momentMs > toMs ? momentMs - toMs : 0;
  }

  PlaceStay until(int endMs) => PlaceStay(place, fromMs, endMs);

  List<num> toJson() => [place.latitude, place.longitude, fromMs, toMs];
}

/// Where the user was over the past [kept], as stays in time order.
///
/// The background location log (`SportStore.loadLocationLog`) holds a fixed
/// number of fixes, which a few active days use up. Folded into stays, two
/// weeks take a fraction of that, so the routines can ask not only where the
/// meals were but on which days the user was there and did NOT eat.
class PlaceHistory {
  const PlaceHistory(this.stays);

  final List<PlaceStay> stays;

  static const Duration kept = Duration(days: 15);

  /// A fix further than this from the asked moment says nothing about it.
  static const Duration tolerance = Duration(minutes: 15);

  /// The place closest in time to [moment], or null when nothing is known
  /// within [tolerance] of it.
  MealPlace? placeAt(DateTime moment) {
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

  /// This history with the fixes of [log] it has not seen yet, and without
  /// what is older than [kept] at [now].
  PlaceHistory extendedWith(List<TrackPoint> log, {required DateTime now}) {
    final oldest = now.subtract(kept).millisecondsSinceEpoch;
    final extended = [...stays];
    final seenUntil = stays.lastOrNull?.toMs ?? 0;
    for (final fix in log.where((fix) => fix.tMs > seenUntil)) {
      _append(extended, fix);
    }
    return PlaceHistory([
      for (final stay in extended)
        if (stay.toMs >= oldest) stay,
    ]);
  }

  /// A gap is bridged only as far as [placeAt] would reach from both sides.
  void _append(List<PlaceStay> extended, TrackPoint fix) {
    final place = MealPlace(fix.lat, fix.lng);
    final last = extended.lastOrNull;
    if (last != null &&
        last.distanceMs(fix.tMs) <= tolerance.inMilliseconds * 2 &&
        last.place.isNear(place)) {
      extended.last = last.until(fix.tMs);
      return;
    }
    extended.add(PlaceStay(place, fix.tMs, fix.tMs));
  }
}

/// The [PlaceHistory], kept on this device only.
class PlaceHistoryStore {
  const PlaceHistoryStore();

  static const _key = 'injection.place_history';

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

  Future<void> save(PlaceHistory history) => _storage.write(
    key: _key,
    value: jsonEncode([for (final stay in history.stays) stay.toJson()]),
  );
}

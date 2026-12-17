import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/named_place.dart';
import 'package:insulink/src/place/place_history.dart';
import 'package:insulink/src/place/place_history_source.dart';
import 'package:insulink/src/place/place_suggestions.dart';

import '../support/secure_storage_mock.dart';

/// The border the user drew decides what is the same place, and what is often
/// visited and has no name is worth suggesting.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const home = GeoPlace(50.2, 7.2);

  /// About 111 m and 333 m north of [home].
  const nextDoor = GeoPlace(50.201, 7.2);
  const downTheRoad = GeoPlace(50.203, 7.2);
  const work = GeoPlace(50.3, 7.3);

  NamedPlace named(String id, GeoPlace center, int radius) =>
      NamedPlace(id: id, name: id, center: center, radiusMeters: radius);

  PlaceStay stay(GeoPlace place, int day, int from, int to) => PlaceStay(
    place,
    DateTime(2026, 12, day, from).millisecondsSinceEpoch,
    DateTime(2026, 12, day, to).millisecondsSinceEpoch,
  );

  group('border', () {
    test('a small one keeps the neighbour out', () {
      final places = NamedPlaces([named('home', home, 50)]);

      expect(home.isNear(nextDoor), isTrue);
      expect(places.resolve(home).isNear(places.resolve(nextDoor)), isFalse);
    });

    test('a wide one takes in what distance alone would split', () {
      final places = NamedPlaces([named('campus', home, 400)]);

      expect(home.isNear(downTheRoad), isFalse);
      expect(places.resolve(home).isNear(places.resolve(downTheRoad)), isTrue);
    });

    test('where two overlap the closer centre wins', () {
      final places = NamedPlaces([
        named('campus', downTheRoad, 1000),
        named('home', home, 200),
      ]);

      expect(places.resolve(nextDoor).namedId, 'home');
    });

    test('renaming replaces, deleting forgets', () {
      final places = NamedPlaces([named('home', home, 100)]);
      final renamed = places.withPlace(
        NamedPlace(id: 'home', name: 'Flat', center: home, radiusMeters: 200),
      );

      expect(renamed.all.single.name, 'Flat');
      expect(renamed.without(renamed.all.single).all, isEmpty);
    });
  });

  test('survives storage, and garbage reads as none', () async {
    final backing = installSecureStorageMock();
    const store = NamedPlaceStore();

    await store.save(NamedPlaces([named('home', home, 150)]));
    final loaded = (await store.load()).all.single;

    expect((loaded.name, loaded.radiusMeters), ('home', 150));

    backing['place.named'] = 'not json';

    expect((await store.load()).all, isEmpty);
  });

  group('suggestions', () {
    final history = PlaceHistory([
      for (final day in [7, 8, 9, 10]) ...[
        stay(home, day, 0, 7),
        stay(work, day, 9, 12),
      ],
      stay(downTheRoad, 11, 10, 18),
    ]);

    test('where the user is often, home marked, the longest first', () {
      final found = PlaceSuggestionFinder(history).find();

      expect(found, hasLength(2));
      expect(found.first.isHome, isTrue);
      expect((found.last.days, found.last.time.inHours), (4, 12));
    });

    test('a named place is not suggested again', () {
      final places = NamedPlaces([named('work', work, 150)]);
      final found = PlaceSuggestionFinder(history.namedBy(places)).find();

      expect(found.single.isHome, isTrue);
    });
  });

  group('account log', () {
    final now = DateTime(2026, 12, 17);

    test('is folded into stays, garbage is refused', () {
      final at = DateTime(2026, 12, 10, 12).millisecondsSinceEpoch;
      final parsed = parseAccountLog(
        '{"success":true,"locations":[{"lat":50.2,"lng":7.2,"time":$at},'
        '{"lat":50.2,"lng":7.2,"time":${at + 60000}}]}',
        now,
      )!;

      expect(parsed.stays.single.fixes, 2);
      expect(parseAccountLog('not json', now), isNull);
    });

    test('only adds what came before', () {
      final kept = PlaceHistory([stay(home, 10, 0, 7)]);
      final account = PlaceHistory([
        stay(work, 9, 9, 12),
        stay(work, 10, 3, 5),
      ]);

      expect(kept.precededBy(account).stays, hasLength(2));
      expect(const PlaceHistory([]).precededBy(account).stays, hasLength(2));
    });
  });
}

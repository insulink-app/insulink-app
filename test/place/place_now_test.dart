import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/place_history.dart';
import 'package:insulink/src/place/place_now.dart';

void main() {
  const home = GeoPlace(50.2, 7.2);
  const work = GeoPlace(50.3, 7.2);

  PlaceStay stay(GeoPlace place, DateTime from, DateTime to) =>
      PlaceStay(place, from.millisecondsSinceEpoch, to.millisecondsSinceEpoch);

  final evening = stay(
    home,
    DateTime(2026, 12, 17, 21),
    DateTime(2026, 12, 17, 23, 20),
  );

  test('the place slept at holds in the morning until a fix comes', () {
    final placeNow = PlaceNow(PlaceHistory([evening]));

    expect(placeNow.at(DateTime(2026, 12, 18, 7, 25)), home);
    expect(placeNow.at(DateTime(2026, 12, 18, 12, 5)), isNull);
  });

  test('a fix in the morning wins', () {
    final morning = stay(
      work,
      DateTime(2026, 12, 18, 7, 10),
      DateTime(2026, 12, 18, 7, 20),
    );

    expect(
      PlaceNow(PlaceHistory([evening, morning]))
          .at(DateTime(2026, 12, 18, 7, 25)),
      work,
    );
  });

  test('a place left in the afternoon does not carry into the morning', () {
    final afternoon = stay(
      work,
      DateTime(2026, 12, 17, 14),
      DateTime(2026, 12, 17, 17),
    );

    expect(
      PlaceNow(PlaceHistory([afternoon])).at(DateTime(2026, 12, 18, 7, 25)),
      isNull,
    );
  });
}

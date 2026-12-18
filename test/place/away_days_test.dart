import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/place/away_days.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/place_history.dart';

/// Which weekdays are spent away is read off the places, not the calendar.
/// Every place and time here is invented.
void main() {
  const home = GeoPlace(50.2000, 7.2000);
  const work = GeoPlace(50.1000, 7.1000);

  /// 2026-12-18 is a Friday.
  final today = DateTime(2026, 12, 18, 9);

  PlaceStay stay(GeoPlace place, int day, int fromHour, int toHour) =>
      PlaceStay(
        place,
        DateTime(2026, 12, day, fromHour).millisecondsSinceEpoch,
        DateTime(2026, 12, day, toHour).millisecondsSinceEpoch,
      );

  /// Nights at home, and at work from Tuesday to Saturday.
  List<PlaceStay> shifts({required bool known}) => [
    for (var day = 1; day <= 17; day++)
      if (DateTime(2026, 12, day).weekday case final weekday)
        if (weekday >= DateTime.tuesday && weekday <= DateTime.saturday) ...[
          stay(home, day, 0, 7),
          if (known) stay(work, day, 8, 17),
        ] else
          stay(home, day, 0, 23),
  ];

  test('learns the days at work, whichever they are', () {
    final away = AwayDays(PlaceHistory(shifts(known: true)), today: today);

    expect(away.weekdays(away: true), {2, 3, 4, 5, 6});
    expect(away.weekdays(away: false), {1, 7});
  });

  test('a day without fixes in its daytime is not away', () {
    final away = AwayDays(PlaceHistory(shifts(known: false)), today: today);

    expect(away.weekdays(away: true), isEmpty);
  });

  test('without a known home no day is away from it', () {
    final away = AwayDays(
      PlaceHistory([
        for (var day = 1; day <= 17; day++) stay(work, day, 8, 17),
      ]),
      today: today,
    );

    expect(away.weekdays(away: true), isEmpty);
  });
}

import 'package:flutter/widgets.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:intl/intl.dart';

/// Names an unnamed place by how far it is from home. The app knows no other
/// name for it, and asking a map service for one would tell it the place.
extension PlaceDistanceText on GeoPlace {
  String distanceText(BuildContext context, GeoPlace home) {
    final kilometres = home.metersTo(this) / 1000;
    final format = NumberFormat.decimalPatternDigits(
      locale: Localizations.localeOf(context).languageCode,
      decimalDigits: kilometres < 10 ? 1 : 0,
    );
    return Locales.string(
      context,
      'profile.pre_bolus.routines.away',
      params: [format.format(kilometres)],
    );
  }
}

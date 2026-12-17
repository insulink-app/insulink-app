import 'geo_place.dart';
import 'named_place.dart';
import 'place_history_source.dart';
import 'place_suggestions.dart';

/// What the places page shows: the named ones, and the ones worth naming.
class PlaceOverview {
  const PlaceOverview({
    required this.named,
    this.suggestions = const [],
    this.home,
    this.lastKnown,
  });

  final NamedPlaces named;
  final List<PlaceSuggestion> suggestions;

  /// Where the nights are spent, which the others are measured from.
  final GeoPlace? home;

  /// The newest place there is a fix for, where a new one starts out.
  final GeoPlace? lastKnown;

  static Future<PlaceOverview> load(DateTime now) async {
    final named = await const NamedPlaceStore().load();
    final history = (await const PlaceHistorySource().read(now)).namedBy(named);
    return PlaceOverview(
      named: named,
      suggestions: PlaceSuggestionFinder(history).find(),
      home: history.home,
      lastKnown: history.stays.lastOrNull?.place,
    );
  }
}

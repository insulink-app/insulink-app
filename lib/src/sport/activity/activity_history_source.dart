import 'package:insulink/src/google_health/health_history_backfill.dart';
import 'package:insulink/src/sport/activity/health_importer.dart';
import 'package:insulink/src/sport/activity/sport_activity_state.dart';
import 'package:insulink/src/sport/sport_state.dart';

/// Steps, distance, calories and weight as a source of the one-time history
/// backfill: each window goes into the activity archive and the weights.
class ActivityHistorySource implements HealthHistorySource {
  ActivityHistorySource(this._sport, this._activity);

  final SportState _sport;
  final SportActivityState _activity;

  @override
  Future<int> backfill(DateTime start, DateTime end) =>
      HealthImporter().importHistory(start, end, _sport, _activity);
}

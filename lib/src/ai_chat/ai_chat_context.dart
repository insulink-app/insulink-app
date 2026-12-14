import 'package:insulink/src/ai_chat/ai_chat_days.dart';
import 'package:insulink/src/ai_chat/ai_chat_glucose.dart';
import 'package:insulink/src/ai_chat/ai_chat_sources.dart';

/// The `data` of `POST /v1/ai/chat` (`docs/AI_DATA_CHAT.md`): daily rows of
/// every domain over the whole history ([AiChatDays]), glucose by hour of day,
/// the HbA1c results and, under `therapy`, the settings review's body (settings,
/// per block statistics and the last 30 days of readings and meals in detail).
/// Numbers only: no meal names, photos or identities leave the phone.
class AiChatContext {
  const AiChatContext({required this.sources, required this.therapy});

  final AiChatSources sources;

  /// The settings review's request without its locale.
  final Map<String, Object> therapy;

  Map<String, Object> toJson() => {
    'now_local': sources.now.toIso8601String(),
    'glucose_range_mgdl': [AiChatGlucose.low, AiChatGlucose.high],
    'days': AiChatDays(sources).toJson(),
    'glucose_by_hour': _glucoseByHour(),
    'hba1c': [
      for (final entry in sources.hba1c)
        {
          'date': entry.time.toIso8601String().substring(0, 10),
          'percent': entry.percent,
        },
    ],
    'therapy': therapy,
  };

  /// Mean glucose for each local hour of the day over the whole history, null
  /// for an hour without readings.
  List<int?> _glucoseByHour() {
    final hours = List.generate(24, (_) => <int>[]);
    for (final entry in sources.archive.entries) {
      final moment = DateTime.fromMillisecondsSinceEpoch(
        entry.key * Duration.millisecondsPerMinute,
      );
      hours[moment.hour].add(entry.value);
    }
    return [
      for (final readings in hours)
        readings.isEmpty
            ? null
            : AiChatGlucose(readings).toJson()['mean'] as int,
    ];
  }
}

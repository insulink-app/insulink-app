import 'package:insulink/src/injection/split_bolus_choice.dart';

/// How fast a photographed meal reaches the blood, as the server's model
/// judged the whole plate.
enum PhotoAbsorptionSpeed { fast, medium, slow }

/// The photo estimate's judgement of how fast the meal is absorbed, and how it
/// would split the meal's bolus for that (`insulink-api`
/// `docs/MEAL_PHOTO_ESTIMATE.md`).
///
/// A suggestion for the split controls: it presets them, the user sees why
/// ([reason]) and changes them freely. It replaces the amount rule
/// ([SplitSuggestion]) for a photographed meal, because amount alone called a
/// large plate of rice slow and held half its insulin back.
class PhotoAbsorption {
  const PhotoAbsorption({
    required this.speed,
    required this.nowPercent,
    required this.overMinutes,
    this.reason = '',
  });

  /// Reads the reply's `absorption`, or null when the server sent none or one
  /// this app does not know: then the amount rule decides as before.
  static PhotoAbsorption? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      return null;
    }
    final speed = PhotoAbsorptionSpeed.values
        .where((entry) => entry.name == json['speed'])
        .firstOrNull;
    if (speed == null) {
      return null;
    }
    return PhotoAbsorption(
      speed: speed,
      nowPercent: (json['now_percent'] as num?)?.toInt() ?? 100,
      overMinutes: (json['over_minutes'] as num?)?.toInt() ?? 0,
      reason: json['reason'] as String? ?? '',
    );
  }

  final PhotoAbsorptionSpeed speed;

  /// Share of the dose to give at once; 100 for no split.
  final int nowPercent;

  /// Time to spread the rest over; 0 for no split.
  final int overMinutes;

  /// One sentence from the model on what decided it, in the app's language.
  final String reason;

  /// The split it suggests, switched on, or null when the whole dose should
  /// go out at once. Checked here again, not taken on the server's word: only
  /// a slow meal, and only a share and a duration the controls can show.
  SplitBolusChoice? get split {
    final offered =
        SplitBolusChoice.nowPercents.contains(nowPercent) &&
        SplitBolusChoice.overMinuteOptions.contains(overMinutes);
    if (speed != PhotoAbsorptionSpeed.slow || !offered || nowPercent <= 0) {
      return null;
    }
    return SplitBolusChoice(
      enabled: true,
      nowPercent: nowPercent,
      overMinutes: overMinutes,
    );
  }
}

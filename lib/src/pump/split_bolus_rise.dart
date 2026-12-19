import 'package:insulink/src/pump/loop/loop_glucose.dart';
import 'package:insulink/src/pump/split_bolus.dart';
import 'package:insulink/src/pump/split_bolus_stop.dart';

/// The opposite of the low guard ([SplitBolusStop]): whether glucose is rising
/// toward the user's high line faster than the spread of a split bolus allows
/// for, so its rest should go out at once.
///
/// A split is chosen for a meal expected to arrive slowly. A rise that reaches
/// the high line within [lookahead] says this one did not, and insulin still
/// held back for up to two hours then only arrives after the peak. The dose
/// the user confirmed stays the same; only its timing changes.
///
/// Without usable sensor data nothing is brought forward: the schedule the
/// user chose stands until there is evidence against it.
class SplitBolusRise {
  const SplitBolusRise({required this.highMgdl});

  static const lookahead = SplitBolusStop.lookahead;

  final int highMgdl;

  bool highAhead(LoopGlucose glucose) =>
      glucose.isUsable &&
      glucose.trendPerMinute > 0 &&
      glucose.projected(lookahead.inMinutes) >= highMgdl;

  /// [plan] with its whole rest due at [now] when [glucose] calls for it,
  /// or null when the plan stands as it is.
  SplitBolusPlan? rushed(
    SplitBolusPlan plan, {
    required LoopGlucose glucose,
    required DateTime now,
  }) => highAhead(glucose) ? plan.atOnce(now) : null;
}

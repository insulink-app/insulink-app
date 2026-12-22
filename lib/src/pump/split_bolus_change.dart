import 'package:insulink/src/injection/split_bolus_choice.dart';
import 'package:insulink/src/pump/pod_store.dart';
import 'package:insulink/src/pump/protocol/pod_bolus_command.dart';
import 'package:insulink/src/pump/split_bolus.dart';

/// What the user is changing a running split bolus to: how much is still to
/// come and over how long it is spread from now. Only the rest can change;
/// what the pod already gave stays given.
///
/// The amount moves on the pod's pulse grid between one pulse and the max
/// bolus. Dropping the rest altogether is the card's cancel, not a change to
/// zero.
class SplitBolusChange {
  const SplitBolusChange({
    required this.plan,
    required this.pulses,
    required this.overMinutes,
    required this.maxPulses,
  });

  /// Starts from [plan] as it stands at [now], up to the max bolus.
  factory SplitBolusChange.of(
    SplitBolusPlan plan, {
    required DateTime now,
    required int maxBolusUnits,
  }) => SplitBolusChange._startingFrom(
    plan,
    now: now,
    maxPulses: maxBolusUnits * 100 ~/ PodBolusAmount.unitHundredthsPerPulse,
  );

  /// The whole rest of [plan], over the shortest of [overMinuteOptions] that
  /// still holds the time it has left at [now].
  factory SplitBolusChange._startingFrom(
    SplitBolusPlan plan, {
    required DateTime now,
    required int maxPulses,
  }) {
    final left = plan.endsAt.difference(now).inMinutes;
    return SplitBolusChange(
      plan: plan,
      pulses: plan.pulses,
      overMinutes: overMinuteOptions.firstWhere(
        (minutes) => minutes >= left,
        orElse: () => overMinuteOptions.last,
      ),
      maxPulses: maxPulses,
    );
  }

  /// How close to its time the next part must be for a change to wait. The
  /// service gives a part within a tick of its time, and the two isolates
  /// share no lock: a change written in the instant a part goes out would plan
  /// that part again. Kept clear of the tick, the change and the send never
  /// meet.
  static const dueSoon = Duration(minutes: 1);

  /// The spreads on offer, the ones the bolus calculator has.
  static const overMinuteOptions = SplitBolusChoice.overMinuteOptions;

  /// The plan the sheet was opened for, untouched.
  final SplitBolusPlan plan;

  final int pulses;
  final int overMinutes;

  /// The max bolus in pulses, the most the rest may be raised to.
  final int maxPulses;

  double get units => pulses * PodBolusAmount.pulseUnits;

  /// Whether more insulin is asked for than was confirmed, which needs the
  /// same confirmation as a bolus. Less, or another spread, does not.
  bool get raises => pulses > plan.pulses;

  /// One pulse less, or null at a single pulse.
  SplitBolusChange? get less => pulses > 1 ? _with(pulses: pulses - 1) : null;

  /// One pulse more, or null at the max bolus.
  SplitBolusChange? get more =>
      pulses < maxPulses ? _with(pulses: pulses + 1) : null;

  SplitBolusChange over(int minutes) => _with(overMinutes: minutes);

  SplitBolusChange _with({int? pulses, int? overMinutes}) => SplitBolusChange(
    plan: plan,
    pulses: pulses ?? this.pulses,
    overMinutes: overMinutes ?? this.overMinutes,
    maxPulses: maxPulses,
  );

  /// A fresh start from [fresh], the plan as the store holds it now, with the
  /// same ceiling. What was set before is dropped on purpose: it was chosen
  /// looking at a rest that has changed since.
  SplitBolusChange restartedFrom(
    SplitBolusPlan fresh, {
    required DateTime now,
  }) => SplitBolusChange._startingFrom(fresh, now: now, maxPulses: maxPulses);

  /// Whether the next part of the plan is being sent, due within [dueSoon] or
  /// overdue at [now], so the service is about to act on it.
  bool busyAt(DateTime now) =>
      plan.sendingSince != null ||
      !plan.parts.first.at.isAfter(now.add(dueSoon));

  /// The plan this change makes when applied at [now].
  SplitBolusPlan planFrom(DateTime now) => plan.changed(
    pulses: pulses,
    over: Duration(minutes: overMinutes),
    from: now,
  );

  /// Writes the changed plan to [store], unless the stored plan is no longer
  /// the one this change started from. Returns whether it was written.
  ///
  /// The service works the plan off in its own isolate. A part on its way to
  /// the pod (the send mark), a part given or the plan ended while the sheet
  /// was open all leave a different plan in the store, and writing over any of
  /// them would plan insulin again that has already gone in. A part about to
  /// go out ([busyAt]) waits for the same reason.
  ///
  /// Either way [store] holds the current plan afterwards.
  Future<bool> applyTo(PodStore store, {required DateTime now}) async {
    await store.reload();
    if (busyAt(now) || !plan.sameAs(store.splitBolus)) {
      return false;
    }
    await store.saveSplitBolus(planFrom(now));
    return true;
  }
}

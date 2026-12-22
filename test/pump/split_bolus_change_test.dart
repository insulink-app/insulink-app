import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/pump/pod_store.dart';
import 'package:insulink/src/pump/split_bolus.dart';
import 'package:insulink/src/pump/split_bolus_change.dart';

import 'fake_secure_storage.dart';

void main() {
  final confirmedAt = DateTime(2026, 11, 9, 18);
  final openedAt = confirmedAt.add(const Duration(minutes: 5));

  /// 2 U over an hour: four parts of 10 pulses from 18:15 to 19:00.
  SplitBolusPlan runningPlan() => SplitBolusPlan.spread(
    40,
    over: const Duration(minutes: 60),
    from: confirmedAt,
    mealKey: 7,
  );

  SplitBolusChange changeOf(SplitBolusPlan plan, {int maxBolusUnits = 10}) =>
      SplitBolusChange.of(plan, now: openedAt, maxBolusUnits: maxBolusUnits);

  Future<PodStore> storeHolding(SplitBolusPlan plan) async {
    final backing = <String, String>{};
    final store = PodStore(FakeSecureStorage(backing), backing);
    await store.saveSplitBolus(plan);
    return store;
  }

  test('starts from the whole rest and the spread that holds its time', () {
    final change = changeOf(runningPlan());

    expect(change.pulses, 40);
    expect(change.units, closeTo(2, 1e-9));
    expect(change.overMinutes, 60);
    expect(change.raises, isFalse);
  });

  test('a rest longer than every spread starts on the longest', () {
    final plan = SplitBolusPlan.spread(
      40,
      over: const Duration(minutes: 120),
      from: openedAt.add(const Duration(minutes: 30)),
      mealKey: 7,
    );

    expect(changeOf(plan).overMinutes, 120);
  });

  test('the amount moves one pulse at a time and only more raises', () {
    final change = changeOf(runningPlan());

    expect(change.less!.pulses, 39);
    expect(change.less!.raises, isFalse);
    expect(change.more!.pulses, 41);
    expect(change.more!.raises, isTrue);
    expect(change.over(30).raises, isFalse);
  });

  test('the amount stops at one pulse and at the max bolus', () {
    final single = SplitBolusPlan.spread(
      1,
      over: const Duration(minutes: 30),
      from: confirmedAt,
      mealKey: 7,
    );
    final full = changeOf(runningPlan(), maxBolusUnits: 2);

    expect(changeOf(single).less, isNull);
    expect(full.maxPulses, 40);
    expect(full.more, isNull);
  });

  test('the changed plan spreads every pulse from now for the same meal', () {
    final changed = changeOf(runningPlan()).less!.over(30).planFrom(openedAt);

    expect(changed.mealKey, 7);
    expect(changed.parts.map((part) => part.pulses), [19, 20]);
    expect(changed.parts.first.at, openedAt.add(const Duration(minutes: 15)));
    expect(changed.endsAt, openedAt.add(const Duration(minutes: 30)));
    expect(changed.sendingSince, isNull);
  });

  test('a change is written while the stored plan is still the same', () async {
    final plan = runningPlan();
    final store = await storeHolding(plan);

    final applied = await changeOf(plan).over(30).applyTo(store, now: openedAt);

    expect(applied, isTrue);
    expect(store.splitBolus!.pulses, 40);
    expect(store.splitBolus!.parts.length, 2);
  });

  test('a change is refused once the service gave a part', () async {
    final plan = runningPlan();
    final store = await storeHolding(plan.afterFirst!);

    final applied = await changeOf(plan).applyTo(store, now: openedAt);

    expect(applied, isFalse);
    expect(store.splitBolus!.pulses, 30);
  });

  test('a change is refused while a part is on its way', () async {
    final sending = runningPlan().sendingAt(openedAt);
    final store = await storeHolding(sending);

    final applied = await changeOf(sending).applyTo(store, now: openedAt);

    expect(applied, isFalse);
    expect(store.splitBolus!.sendingSince, isNotNull);
  });

  test('a change waits while the next part is due within a minute', () async {
    final plan = runningPlan();
    final store = await storeHolding(plan);
    final almostDue = plan.parts.first.at.subtract(const Duration(seconds: 30));

    final applied = await changeOf(plan).less!.applyTo(store, now: almostDue);

    expect(changeOf(plan).busyAt(almostDue), isTrue);
    expect(changeOf(plan).busyAt(openedAt), isFalse);
    expect(applied, isFalse);
    expect(store.splitBolus!.pulses, 40);
  });

  test('a refused change starts again from the plan as it is now', () {
    final plan = runningPlan();
    final later = openedAt.add(const Duration(minutes: 15));

    final restarted = changeOf(
      plan,
      maxBolusUnits: 3,
    ).more!.over(120).restartedFrom(plan.afterFirst!, now: later);

    expect(restarted.plan.pulses, 30);
    expect(restarted.pulses, 30);
    expect(restarted.raises, isFalse);
    expect(restarted.overMinutes, 60);
    expect(restarted.maxPulses, 60);
  });

  test('a change does not bring back a plan that ended', () async {
    final plan = runningPlan();
    final store = await storeHolding(plan);
    await store.clearSplitBolus();

    final applied = await changeOf(plan).applyTo(store, now: openedAt);

    expect(applied, isFalse);
    expect(store.splitBolus, isNull);
  });

  test('a plan is the same only with the same parts and send mark', () {
    final plan = runningPlan();

    expect(plan.sameAs(runningPlan()), isTrue);
    expect(plan.sameAs(plan.sendingAt(openedAt)), isFalse);
    expect(plan.sameAs(plan.afterFirst), isFalse);
    expect(plan.sameAs(null), isFalse);
  });
}

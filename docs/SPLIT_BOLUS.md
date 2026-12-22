# Split bolus

> Not a medical device. How much goes in now and over how long the rest is spread
> is a therapy decision and belongs to the user.

For drinks and meals that are absorbed slowly, the bolus calculator offers
**"Verzögert abgeben"**: a share goes out at once (0/25/50/75 %), the rest is
spread over 30 to 120 minutes. Only with a pod paired and only while the
background service runs, because the service gives the later parts.

For a fatty meal a note under the switch points the split out
(`SplitSuggestion`, settings topic "Split-Vorschlag"). The limit starts at 30 g
fat, what the eat timer uses, but changing it leaves the eat timer alone. With
the automatic switch, off by default, the calculator also sets the split, with
the share and duration from the settings, and the note says so. It follows the
meal, so it is off again when the fat falls below the limit. Once the user
touches the controls, their choice stands for that bolus. Fat is only known for
a photographed meal or picked products; typed carbs alone suggest nothing.

The amount of carbohydrates suggests nothing. It did at first (from 90 g), and
that split 102 g of fried rice 50 % over an hour: the carbs were in the blood
long before the second half of the insulin, and glucose peaked at 318. A large
meal is not a slow one. The eat timer still treats 90 g as slow, which only
drops its waiting time and delays no insulin.

## Why not the pod's own extended bolus

The DASH bolus command (`0x17`) has fields for an extended part, and the `0x1a`
interlock would need extra half-hour segments in its table. That encoding is not
documented for DASH in any open source, and AndroidAPS and Loop do not offer it.
A wrong byte there is a wrong dose, so `PodProgramBolusCommand` keeps those
fields zero. Adding it needs a BLE HCI capture of the original PDM giving an
extended bolus, turned into known-answer tests like the J-PAKE ones.

So the rest goes out as **ordinary boluses every 15 minutes**
(`SplitBolusPlan.partEvery`), in whole pulses, through the same verified
`BolusDelivery` path every other bolus takes, with the same ceilings.

## Where things live

| Piece | File |
|---|---|
| Plan + parts | `lib/src/pump/split_bolus.dart` |
| Stop reasons + low guard | `lib/src/pump/split_bolus_stop.dart` |
| Rest at once on a rise | `lib/src/pump/split_bolus_rise.dart` |
| Stored in the pod store (`pod.split_bolus`, cleared on `forgetPod`) | `lib/src/pump/pod_split_bolus.dart` |
| Controls + how a dose divides | `lib/src/injection/injection_split_bolus.dart`, `split_bolus_choice.dart` |
| Gives the parts, logs each | `lib/src/cgm/service/split_bolus_runner.dart`, `split_bolus_part_log.dart` |
| Overview card with "Ändern" and "Abbrechen" | `lib/src/overview/split_bolus_card.dart` |
| Changing the rest | `lib/src/pump/split_bolus_change.dart`, `lib/src/overview/split_bolus_change_sheet.dart` |

## Load-bearing rules (each one was a bug first)

- **Parts run inside the pod chain** (`CgmTaskHandler._tickPodChain`, between
  the watch and the automation). They hold the service's lease owner, which the
  poll and the loop share on purpose, so beside the chain a part could open a
  second session on the pod.
- **A part is marked as sending before it goes out.** A fresh process finding
  the mark never sends that part again: it may have gone in. The mark is
  compared in milliseconds (`markedAt`), because the stored copy keeps no
  microseconds and `DateTime.now()` has them. Comparing with `==` never
  matched and silently dropped parts.
- **After the send the plan is settled against the store as it is now.** A
  cancel, or a new plan started meanwhile, is left alone; a dose that went in
  is logged either way.
- **The app does not resolve the service's in-flight part as stranded**
  (`BolusDispatcher.resolveStranded`): the service writes its pending bolus
  record with `byService`, and the app leaves such a record alone for
  `serviceSendGrace` (`docs/ALARMS.md`, notification doses use the same rule).
- **"Not now" is retried, everything else ends the plan and says so.** The pod
  bolusing, a micro bolus queue that is too long, or the link held by the app
  (`pump.bolus.link_busy`) wait for the next tick. A refusal, an unknown
  outcome, no pod, or a part more than 15 min overdue drop the rest with a
  notification. A failed first part (the "now" share) drops the rest too. An unknown outcome gets its own message, never
  "not delivered": the part may be in the body, and the user must not inject it
  again. An error escaping the delivery path counts as unknown and notes the
  part as possibly given, as the app's dispatcher does.
- **The meal must still be logged.** Deleted (or its time edited), the plan
  stops with a notification: its rest would be insulin for food that did not
  happen.
- **Low guard.** No part goes out when glucose is at the user's low line or its
  trend reaches it within 30 min (`SplitBolusStop`); the rest is dropped
  with a notification. The loop lowers basal on a low, but these are boluses.
  Without usable sensor data the part still goes, as a pump's extended bolus
  would.
- **Rise guard.** A split assumes the meal arrives slowly. While glucose is
  rising and its trend reaches the user's high line within 30 min
  (`SplitBolusRise`, the low guard's lookahead), the runner turns everything
  still planned into one part due now (`SplitBolusPlan.atOnce`) and says so in
  a notification. The dose is the one the user confirmed, only earlier, and
  the part still passes the low guard and the delivery ceilings. Without it a
  102 g meal split over an hour ran from 86 to 224 in 45 minutes while half
  its insulin kept to the 15 minute schedule, and peaked at 318. No usable
  sensor data brings nothing forward.
- **The plan check per tick is one key read** (`containsKey`); opening the pod
  store decrypts the whole keystore.

## Changing a running plan

"Ändern" on the overview card opens a sheet for the rest only: the amount on
the pulse grid, from one pulse up to the max bolus, and one of the calculator's
spreads. Applied, the rest is spread anew from that moment
(`SplitBolusPlan.changed`), so the first part follows 15 minutes later, and it
keeps the plan's `mealKey`, so insulin on board and the carb cover follow the
changed plan without anything else to update.

- **More insulin passes the bolus gate** (`GuardedAction.bolus`), as the bolus
  it was confirmed with did. Less insulin or another spread does not, like the
  cancel.
- **A change is only written over the plan the sheet was opened for**
  (`SplitBolusChange.applyTo` reloads the store and compares with
  `SplitBolusPlan.sameAs`). A part on its way, a part given meanwhile or a plan
  that ended refuse it with a message; written anyway, the change would plan a
  part again that already went in. The card's button is off while the send
  mark is set, and the sheet then starts again from the plan as stored.
- **A change waits while the next part is due within a minute or overdue**
  (`SplitBolusChange.busyAt`). The app and the service share no lock, so both
  checking the store right before they write still leaves an instant in which
  a change could land on a part going out. Kept a minute clear of every part's
  time, the two never meet. The rise guard can bring a part forward at any
  tick; that is the one case this does not cover, and it needs the change and
  the rushed send to fall into the same few milliseconds.
- **The sheet reads the plan from the store when it opens**, not from the
  overview's copy, which may be a part behind the service.
- **The service reads the store again right before it marks a part as
  sending** (`SplitBolusRunner._give`). Between opening the store and the mark
  it reads glucose, the profile and the meal log, and a plan changed or
  cancelled in that time used to be written back from the service's older copy.
- Every part still passes the low guard and the delivery ceilings when it falls
  due, so a raised rest cannot go past the max bolus per part or per hour.

## Insulin on board and carb cover

- The rest still planned counts as insulin on board **in full**
  (`InsulinOnBoardParts.planned`), for the calculator, the high-alarm correction
  and the loop. Parts past their lateness window stop counting, so a plan no
  service worked off cannot hold back corrections for good. The active-insulin
  page shows it as "noch geplant", not as delivered (`pumpGiven`).
- Each part is logged as its own carb-free, pump-delivered meal entry at the
  time it went in, so its insulin decays from the right moment. Booking it onto
  the meal would date it back and understate insulin on board.
- Each part carries **`split_of`** (the meal's `logKey`), and the plan its
  `mealKey`. The loop's carb cover caps a meal at the insulin dosed for it;
  `CarbsOnBoard.coverUnits` counts the meal's parts and the rest still planned
  for it. Without that, a split read as correction insulin and the loop withheld
  basal while the carbs came in.
- The API stores `split_of` and `delivered_by_pump` and hands them back only
  when set (insulink-api#116). The app merges a pull by JSON content, so a field
  the API drops doubles the meal and its insulin.
- A part opens no window of its own in the factor tuning (`TuningDoseFinder`):
  carb-free, it would read as a correction while its meal's carbs come in.
- A part logs the glucose read for it, or 0 without a reading: the forecast
  model folds a dose's glucose into its glucose channel, so the meal's own value
  an hour later would be a false reading.

## What the split is suggested from

`SplitSuggestion.choiceFor` decides whether the calculator suggests a split
(and, with the automatic switch on, sets it):

- A **photographed meal** whose estimate carries an absorption judgement
  (`PhotoAbsorption`, insulink-api `docs/MEAL_PHOTO_ESTIMATE.md`) goes by that
  alone. Fast or medium suggests nothing however many carbs it holds; slow
  suggests the model's own share and duration. `PhotoAbsorptionNote` shows the
  speed, the suggestion and the model's reason under the foods.
- **Every other meal** (typed carbs, products, an estimate without the
  judgement) goes by the user's fat limit and their own share and duration.

The amount alone once split 102 g of fried rice 50 % over an hour; glucose
peaked at 318. The app checks the judgement again (`PhotoAbsorption.split`)
and never takes a share or duration its controls cannot show.

The controls start from the suggested shares even when nothing switches on by
itself, so a split switched on by hand lands on them.

## Known limits

- The app killed while its "now" share is on the way leaves the plan running:
  the dispatcher that would drop it on a failure is gone. The next launch
  reports that share as unknown (`resolveStranded`); the rest still comes.

- Moving a meal's time afterwards breaks the link; its parts then read as
  correction again (the loop gives less, never more).
- The per-hour limit is the max bolus. Another bolus during a split can reach
  it, which refuses the next part and ends the plan with a notification.
- A part is written to the meal log by the service; a meal saved in the app at
  the same moment from a stale list can overwrite it (the pre-warning's
  countermeasures share this).

# Eat timer

> Not a medical device. Whether and how long to wait between a bolus and a meal
> is a therapy decision and belongs to the user.

Most highs after a meal come from insulin that starts acting later than the
carbs. The pre-bolus offer (`docs/PRE_BOLUS.md`) helps with routine meals only.
The eat timer helps with any meal dosed in the calculator: after the bolus it
counts down and says when to start eating. It doses nothing.

Off by default (`EatTimerSettings`, Settings, Wait before eating), because it
asks the user to wait with insulin already acting. The longest wait is theirs to
choose (15 min, 5 to 30).

## How long (`EatWait`)

From nothing at 25 mg/dL above the user's low line up to the longest wait 40
mg/dL higher. A falling glucose shortens it, so the trend alone never reaches
that floor during the wait. Under 5 min it is not worth asking for.

Every doubt ends in **eat now**, which is what happens without the feature:

- no usable reading (`LoopGlucose`), or the service is not running, since then
  nobody could end the wait
- less than 25 mg/dL above the low line, or falling faster than 1 mg/dL a minute
- 90 g of carbs or 30 g of fat and more: there the insulin tends to act before
  the carbs. On 20 days of one user's data (97 meals) glucose went under 75
  within 4 h after 27 % of the meals from 90 g, against 6 % of the smaller ones

## When it starts

Once the dose is known to be in, never when it is sent: `BolusDispatcher` runs
`onDelivered` only for a dose the pod confirmed. Waiting for insulin that was
refused would only mean a late meal. A dose logged by hand counts as given.

It does not start for

- less than 20 g of carbs, a snack or the treatment of a low
- a split bolus, which holds insulin back on purpose
- a meal that had a pre-bolus, which had its head start already
- a dose given from a notification, which does not go through the calculator

## What ends it (`EatTimerCheck`)

The service looks on every watchdog tick (30 s). When the time is up, or at once
when one of the glucose limits above no longer holds, it posts "Eat now" (id
`142`) once, in silent mode too: the bolus is acting and the user is waiting
for exactly this. The overview card shows the time left, then "Eat now" for 15
min, and "I'm eating" ends it at any point.

The record (`EatTimerStore`) lives in secure storage, so it survives a restart
of the service and both isolates see it. The card polls it every 5 s.

## Ceilings

- The limits come from one user's data and from the pre-bolus margins, not from
  a study.
- Insulin still on board from an earlier dose counts only through the trend.
- The meal is logged when the bolus is confirmed, so its time in the log is up
  to one wait earlier than the first bite.

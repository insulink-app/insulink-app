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

"Eat now" without a wait is not shown anywhere, no card, no notification: it is
what the user does anyway. Such a meal only ends a timer still running for an
earlier one.

## Before the bolus

The bolus page already says the wait under the dose (`EatWaitPreview`), with
the same `EatWait` rule and the same reading the timer will start with, so the
number shown is the one that counts down. It stays away wherever the timer
would not start: the setting off, under 20 g, a pre-bolus, a split, no dose.
The reading can move until the pod confirms, so the countdown may differ by a
minute or two.

## When it starts

Once the dose is known to be in, never when it is sent: `BolusDispatcher` runs
`onDelivered` only for a dose the pod confirmed. Waiting for insulin that was
refused would only mean a late meal. A dose logged by hand counts as given.

It does not start for

- less than 20 g of carbs, a snack or the treatment of a low
- a split bolus, which holds insulin back on purpose
- a meal that had a pre-bolus, which had its head start already
- a dose given from a notification, which does not go through the calculator

The record carries the meal's `Meal.logKey` (`meal_key`), so the overview can
open the meal waited for. A record written before the key was kept still
parses, without one.

## Unmissable

The pod confirms the dose after the calculator has closed, so the wait used to
start unseen and only showed later as a grey strip on the overview. Now it is
said three times, from the moment it starts:

- **A dialog** (`EatTimerPrompt`), while the app is in front: "Wait 12 min
  before eating" with the time to eat. It is shown on the navigator the
  calculator was on, which outlives the calculator. A dose logged by hand starts
  the timer only after the calculator has closed, so the close does not pop the
  dialog instead.
- **A notification** with a live countdown (below).
- **The overview card** at the top of the overview, on the accent fill, the
  time left as large as a tile value. A tap opens the meal in the meal detail
  sheet (photo, foods, carbs, bolus); for a record without a meal key, or a meal
  deleted or moved to another time since, the card opens nothing.

## The notification

One id (`EatTimerShade.notificationId`, `142`) for the wait and for "Eat now",
so the one replaces the other.

**The service isolate posts both.** Its notification plugin is the one
initialised with the alarm channels, and it already owns "Eat now". The wait
may start in the UI isolate (`BolusDispatcher.onDelivered`), so the UI only
asks: `EatTimerShade.nudge()` sends `eat_timer_changed` to the service, which
runs the check at once. The watchdog tick (30 s) is the fallback when that
message is lost. A wait always has a running service behind it: without one
there is no usable reading, and so no wait.

- The wait posts once per timer (`EatTimerCheck` lives as long as the service);
  a restarted service posts it again, which only refreshes it
  (`onlyAlertOnce`).
- Android counts it down itself (`usesChronometer`, `chronometerCountDown`,
  `when` = time to eat), so no tick refreshes it.
- It is ongoing: a swipe cannot lose it while waiting. Should no service be left
  to replace it, Android takes it away by itself once the card would be gone
  too (`timeoutAfter` = wait + 15 min).
- "I'm eating" takes it (or "Eat now") off the shade from the UI isolate
  directly: cancelling needs no initialised plugin. A tick that raced that
  withdraws the wait it posted once it finds the record gone.

## What ends it (`EatTimerCheck`)

The service looks on every watchdog tick (30 s). When the time is up, or at once
when one of the glucose limits above no longer holds, it posts "Eat now" over
the wait once, in silent mode too: the bolus is acting and the user is waiting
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

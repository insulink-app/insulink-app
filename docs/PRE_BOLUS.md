# Pre-bolus before routine meals

Most of the day's highs come from meals whose insulin starts working after the
carbs do. A meal the user eats at the same place at about the same time most
days is predictable, so the app offers part of its bolus ahead of it. The offer
is a notification with a button. Nothing is ever given without the tap.

Off by default (`pre_bolus_offer`, Settings, Notifications, Glucose): it offers
insulin, so it has to be chosen.

## What counts as a routine (`MealRoutineFinder`)

- A **meal start** is the first logged meal of at least 20 g after 90 min
  without one, so a dessert does not open a routine of its own.
- Each meal gets a **place**: where the user was 20 min before it (the offer's
  lead), read off the background location log. That log holds only a few days
  (`SportStore`, 8640 fixes), so places are read while they still can be and
  kept per meal in `MealPlaceStore` (secure storage, this device only). The meal
  log itself carries no place; adding one would change the sync contract.
- Meal starts that share a kind of day (weekday or weekend), a place (within
  250 m) and a time (within 30 min) form a cluster. It is a routine with at
  least 3 days that cover at least half of the days of that kind with any placed
  meal. The usual time and size are the medians.

The place is taken BEFORE the meal on purpose. For the canteen the offer has to
find the user in the lecture hall twenty minutes earlier, not at the canteen.

## When the offer goes up (`PreBolusPlanner`, `PreBolusCheck`)

On the service's watchdog tick, at most once a minute, from 20 to 10 min before
the usual time, once per routine and day. All of these have to hold:

- The current place (newest fix, at most 15 min old) is the routine's place.
- No meal of 10 g or more in the last hour, and no pre-bolus still waiting.
- The glucose passes the loop's trust boundary (`LoopGlucose`), is at least
  25 mg/dL above the user's low line, and does not fall faster than 1 mg/dL per
  minute.
- A pod is paired: the button delivers through it.

## How big it is

Half the routine's usual carbs, through the calculator's own formula
(`ProfileBolusState.suggestedBolus`): a reading under target takes some off,
insulin already on board takes off the correction part, and the result is
snapped to the pod's pulse grid. Below 0.3 U there is no offer.

## After the tap

The button rides the pre-warning's plumbing (`preBolusAction`,
`AdvisoryActionRunner`): the service delivers, logs a carb-free entry and keeps
an `OpenPreBolus` record of it. A meal logged between the offer and the tap
refuses it.

The record matters because the calculator never takes insulin on board off the
MEAL part of a dose. Without it the meal would get those units a second time.
With it the injection sheet moves the pre-bolus out of insulin on board and
takes what of it still acts off the whole suggestion (`PreBolusCredit`), and
names it under the bolus field. Confirming the meal sets the pre-bolus entry's
`split_of` to the meal, which is how the loop counts it as covering those carbs
(`CarbsOnBoard.coverUnits`) and why the next sheet does not take it off again. A
photographed meal delivered from its own notification links it the same way.

A snack or rescue carbs in between do not use the pre-bolus up; only the
calculator links it. After 2 h it is just insulin that was given.

If 30 min pass with no meal logged, a warning goes up once, even in silent mode:
that insulin is acting with nothing against it. Until a meal links it, the loop
sees it as uncovered insulin and holds back accordingly.

## Ceilings

- Without a fresh location fix (battery saver, location off) there is no offer.
- The place log starts filling from the day this shipped, so routines appear
  after three matching days.
- Holidays count as weekdays.

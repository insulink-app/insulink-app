# Pre-bolus before routine meals

Most of the day's highs come from meals whose insulin starts working after the
carbs do. A meal the user eats at the same place at about the same time most
days is predictable, so the app offers part of its bolus ahead of it. The offer
is a notification with a button. Nothing is ever given without the tap.

Off by default (Settings, Notifications, Glucose): it offers insulin, so it has
to be chosen. Two numbers belong to the user (`PreBolusSettings`):

| Setting | Key | Default | Range |
|---|---|---|---|
| Lead before the meal | `pre_bolus_lead_minutes` | 20 min | 5 to 45 |
| Share of the usual meal | `pre_bolus_share_percent` | 50 % | 10 to 100 |

## What counts as a routine (`MealRoutineFinder`)

Nothing is entered by hand. The finder reads the last 14 days fresh each time,
so a new timetable replaces the old routines by itself.

- A **meal start** is the first logged meal of at least 20 g after 90 min
  without one (`EatingLog`), so a dessert does not open a routine of its own.
- Starts within 30 min of each other, with the user at the same **place** (within
  250 m) one lead before the meal, form a candidate. Its usual time and size are
  the medians.
- The candidate is then put to the question the offer stands for: of the days
  the user **was at that place at that time and had not eaten yet**, on how many
  did a meal follow, at most 30 min later than usual? It needs 3 such days in
  all, and on days like today (weekday or weekend) at least 2 and at least half.

Days spent elsewhere do not count against a routine. They did in the first
version, and dinner at home was never found because of the evenings out. Weekdays
and weekends add up to the 3 days but are judged apart, or a weekday breakfast
would wake the user on a Saturday.

The place is taken BEFORE the meal on purpose. For the canteen the offer has to
find the user in the lecture hall, not at the canteen.

### Places (`PlaceHistory`)

The background location log keeps a fixed number of fixes, which lasts a few
days. Once an hour it is folded into stays (place, from, to) kept for 15 days in
secure storage, on this device only. A moment more than 15 min from any fix has
no place and counts neither way.

## When the offer goes up (`PreBolusPlanner`, `PreBolusCheck`)

On the service's watchdog tick, at most once a minute, in the 10 min after the
lead begins (never past the usual time). At most one offer in 90 min. All of
these have to hold, and no setting turns them off:

- The current place (newest fix, at most 15 min old) is the routine's place.
- No meal of 10 g or more in the last hour, and no pre-bolus still waiting.
- The glucose passes the loop's trust boundary (`LoopGlucose`), is at least
  25 mg/dL above the user's low line, and does not fall faster than 1 mg/dL per
  minute.
- A pod is paired: the button delivers through it.

## How big it is

The chosen share of the routine's usual carbs, through the calculator's own
formula (`ProfileBolusState.suggestedBolus`): a reading under target takes some
off, insulin already on board takes off the correction part. The result is held
to the user's maximum bolus and snapped to the pod's pulse grid. Below 0.3 U
there is no offer.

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
that insulin is acting with nothing against it. It is taken back when a meal is
logged, and comes for a pre-bolus already given even after the offer was turned
off. Until a meal links it, the loop sees it as uncovered insulin and holds back
accordingly.

## Ceilings

- Without a fresh location fix (battery saver, location off) there is no offer.
- A routine appears after three matching days with a known place.
- The usual size counts the first entry of a sitting only, so a meal logged in
  several parts is offered too little rather than too much.
- Holidays count as weekdays.

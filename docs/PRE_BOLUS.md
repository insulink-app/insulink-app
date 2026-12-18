# Pre-bolus before routine meals

Most of the day's highs come from meals whose insulin starts working after the
carbs do. A meal the user eats at the same place at about the same time most
days is predictable, so the app offers part of its bolus ahead of it. The offer
is a notification with a button. Nothing is ever given without the tap.

The settings have a page of their own (`PreBolusSection`, Settings,
Pre-bolus). Its switch is off by default: it offers insulin, so it has to be
chosen. Off, no routine is looked for and nothing is collected for one; what was
kept before stays on the device. Four numbers belong to the user (`PreBolusSettings`):

| Setting | Key | Default | Range |
|---|---|---|---|
| Lead before the meal | `pre_bolus_lead_minutes` | 20 min | 5 to 45 |
| Share of the usual meal | `pre_bolus_share_percent` | 50 % | 10 to 100 |
| Remind again after | `pre_bolus_snooze_minutes` | 15 min | 5 to 60 |
| Period to look for patterns | `pre_bolus_window_weeks` | 12 weeks | 1 to 26 |

## What counts as a routine (`MealRoutineFinder`)

Nothing is entered by hand. The finder reads the history fresh once an hour
(`RoutineSource`), so a new timetable replaces the old routines by itself.

- A **meal start** is the first logged meal of at least 20 g after 90 min
  without one (`EatingLog`), so a dessert does not open a routine of its own.
- Starts within 30 min of each other, with the user at the same **place** (within
  250 m, or inside the same named place) one lead before the meal, form a
  candidate. Its usual time and size are
  the medians.
- The candidate is then put to the question the offer stands for: of the days
  the user **was at that place at that time and had not eaten yet**, on how many
  did a meal follow, at most 30 min later than usual? It needs 3 such days in
  all, and on days like today (an away day or a day at home, see below) at
  least 2 and at least half.

Days spent elsewhere do not count against a routine. They did in the first
version, and dinner at home was never found because of the evenings out. Both
kinds of day add up to the 3 days but are judged apart, or the breakfast before
work would wake the user on a day off.

The place is taken BEFORE the meal on purpose. For the canteen the offer has to
find the user in the lecture hall, not at the canteen.

**The place slept at holds until the first fix of the morning** (`PlaceNow`).
The phone takes no fix while it lies still, so after a night at home the first
fix often comes only when the user leaves, and the offer before breakfast found
no place at all. When no fix lies within 15 min of the offer moment, the place
of the newest stay counts if that stay ended last evening (from 18:00) or later
and it is still before noon. A fix after waking wins. The ceiling: a phone that
moved without fixes, because location is allowed only while in use, claims the
same; the onboarding asks for location all the time for that reason.

### Days like today (`AwayDays`)

Which days are alike is learned from the places, not taken from the calendar.
A day is an **away day** when the user spent at least 4 of the 12 hours from
07:00 somewhere other than home, and a weekday is an away day when at least half
of its last 8 occurrences with known places were. Someone working Tuesday to
Saturday gets those five as away days and Sunday and Monday as days at home;
someone working from home, or without a known home, has one kind of day only.
A weekday with no fix in its daytime is a day at home. The place history reaches
back as far as the account keeps fixes, so this does not wait for the meal log.

A routine found on one kind holds on that kind's weekdays (`MealRoutine.weekdays`).
The offer looks for today's kind only, so it never fires on a weekday the routine
does not hold on.

**Why not Monday to Friday.** The first version split weekdays from weekends.
Many people do not work Monday to Friday, and their routines were judged on the
wrong days.

**Why not each weekday on its own.** Tried first, on real data: with 2 meals
needed on the same weekday, a meal log of three weeks found almost nothing, and
over nine weeks the offers fell to two thirds and covered a third fewer meals,
with a lower hit rate. A weekday recurs once a week; a kind of day recurs several
times. Learned kinds kept the hit rate of the old split (about three quarters of
offers followed by a meal within 50 min) with nearly the same coverage, and
follow a timetable that is not Monday to Friday.

Rotating shifts do not fit a weekday at all. For them the place rule (only days
at the place count) and the routines counted from getting up do the work.

### Counted from getting up (`RoutineClusterSearch`, `WakeUpDetector`)

Breakfast often follows getting up, not the clock. Someone who gets up between
06:00 and 09:30 and eats half an hour later has no clock routine: the meals are
spread over four hours, and a 30 min slot catches a few of them at best. So
each candidate is looked for on two axes, the clock and the minutes since
getting up, and the one that gathers more meals wins. With as many meals on
both, the tighter one wins (mean distance from the median), and on a tie the
clock: it needs no band, and a steady morning explains the meal either way.

- **Getting up** is the end of the night's sleep in the minute pulse
  (`NightSleepDetector`, `docs/COMPRESSION_LOWS.md`, the same reading the
  compression filter uses). A sleep still running at 10:30 has no wake-up. Days
  without a band have none either; their meals count on the clock only.
- A meal counts from getting up only within 4 h of it, so lunch and dinner stay
  on the clock.
- A routine that follows the wake-up keeps the median offset
  (`afterWakeMinutes`) and the earliest and latest wake-up it was seen after
  (`wakeSpan`). It is asked, like every routine, on the days the user was at
  the place at the offer moment and had not eaten, and only on days with a
  wake-up inside that span, widened by 30 min.
- The settings list shows it as "~30 min nach dem Aufstehen" instead of the
  offer time, under the median clock time of its meals.

**Why the pulse and not Health Connect.** The sleep sessions the Google Health
app writes are finer, but they arrive when the band syncs, often hours later
(`docs/SLEEP_IMPORT.md`). The offer needs the morning while it happens, so the
live signal has to be the pulse; learning from the same reading keeps the
learned offset in step with what the offer waits for. The pulse store keeps 90
days, so a longer window reaches back no further for wake-ups.

**Going to bed is not built.** It could be read off the same night, but at the
moment an evening snack's offer would have to go up the user is not in bed yet:
the offer would need a forecast of the bedtime, which is a clock routine in
disguise.

### How far back (`PlaceRoutines`)

The window is what the user chose, but a place the user is at most days does not
use all of it. There only the last 10 visits on days like today count, and never
less than 14 days: at home that is about two weeks of away days, or about five
weeks of days at home for someone with two of them a week, while a friend's flat
visited twice a month fills the window. Looking back the whole window everywhere
was tried on real data and made the offers worse, because habits long over at
home kept raising them: the hit rate fell from about three quarters to about
three fifths. Because the kinds pool several weekdays, the 10 visits stay enough
evidence; per weekday they would be two.

### What is kept for it

Both logs on the device forget too early, so two histories carry on where they
stop, in secure storage on this device only, for as long as the longest window:

- `PlaceHistory`: the background location log folded into stays (place, from,
  to). Ways older than two days are thinned to a point per 10 min. A moment more
  than 15 min from any fix has no place and counts neither way. Half an hour at
  a place makes a visit.
- `EatingLog`: time and carbs of what fell out of the meal log's 200 entries. The
  meal log wins for the time it covers. If the two do not meet, because the offer
  was off for weeks, the older part is dropped: the gap would read as days
  without eating.

The eating log fills from the day the offer is turned on, with what the meal log
still holds. The places are filled up once from the account, which keeps every
fix (`PlaceHistorySource`). A rarely visited place still needs three visits with a
logged meal.

### Showing them (`RoutineOverviewSection`)

The settings page lists what is found right now in one list: the day as a line
with a circle per meal (its area is the carbs), then a row per routine with the
weekdays it holds on ("Di Mi Do Fr Sa", or "Täglich" when on both kinds) and the
days it rests on. A meal found on both kinds is one row (`MealRoutine.isSameMealAs`). `RoutineOverview` runs the same finder in the
UI isolate and writes nothing, because the service owns the histories.

A place shows the name the user gave it (`docs/PLACES.md`). Without one, home is
where the user spends most of midnight to five (`PlaceHistory.home`) and anywhere
else is its distance from there. Tapping a row opens its sheet (`RoutineSheet`):
the switch for its offer, and the button on to its place. The list itself
shows no map and looks up no address: either would hand the places to somebody
else's server without being asked.

### Switched off (`SwitchedOffRoutines`)

A routine is learned, so deleting it would not last: the next hourly search
finds it again. "Delete" and "switch off" are therefore one thing. A switched-off
routine brings no offer and stays in the list, dimmed and marked "Aus", so it can
be switched on again from the same sheet. The finder keeps learning it, so its
time and place stay current while it is off.

Nothing about a routine stays the same between two searches, so it has no id.
The entry keeps what identifies it instead, and a routine found again matches
when all three hold:

- the same place: the same named place, or within 250 m of the stored
  coordinates, so it still matches after the place is named and on a phone
  that does not know the name;
- the same anchor: on the clock, or counted from getting up;
- about the same time: the clock minute, or the minutes after getting up,
  at most 30 min apart, as far as the meals of one routine lie apart.

The day kind is not part of it: switching off breakfast at home switches it off
on every day. A routine that moves more than 30 min, or to another place, is a
new one and offers again.

`RoutineSource` reads the list fresh on every tick, so the switch acts without a
service restart. It is stored under `pre_bolus_routines_off` and rides the
account's settings blob with the other settings (`ProfileSettings`), so it
survives a reinstall. It holds the place's coordinates, which the account's
location log already keeps; the name of a named place stays on the phone. An
offer put off before the switch (`PreBolusSnooze`) still comes back once: the
user asked for that one.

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

A routine that follows the wake-up is placed on today first (`RoutineSource`,
`MealRoutine.on`): its meal is today's wake-up plus the offset, and the offer
opens the lead before that. Until the pulse shows the user up, and after a
wake-up outside the routine's span (up at 03:00 for half an hour), it is not
there at all. Today's wake-up (`WakeUpSource`) is read off the stored pulse on
every tick until 11:00, because a user back in bed within 20 min moves the end
of the night on. The pulse has to stay up for 10 min before it counts, and the
band's pulse reaches the store every 5 min, so the wake-up is known about
10 to 15 min after it happened. That is why such an offer may go up until the
meal's usual start instead of only in the first 10 min: late, it still
covers part of the meal.

## How big it is

The chosen share of the routine's usual carbs, through the calculator's own
formula (`ProfileBolusState.suggestedBolus`): a reading under target takes some
off, insulin already on board takes off the correction part. The result is held
to the user's maximum bolus and snapped to the pod's pulse grid. Below 0.3 U
there is no offer.

## Putting it off (`PreBolusSnooze`)

The second button brings the offer back later, counted from the tap, and as
often as it is pressed. Only the meal and the time are kept, never the dose: the
new offer is sized for the glucose and the insulin on board of that moment, and
passes the same glucose limits. If they do not allow it, it waits up to 15 min
and then lapses. A meal logged in between ends it. The place no longer matters,
because the user said themselves that the meal is still coming.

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

## Marked by hand (`PreBolusMark`)

A bolus typed on the calculator can be a pre-bolus too, for a meal no routine
knows about. With a bolus above zero, the bolus card shows a segment switch
under the active insulin line: "Korrektur" (or "Mahlzeit" with carbs entered,
the default) or "Vorbolus". Marked, the line under it says the next meal takes
it off.

Carbs entered with a pre-bolus only size it: "for how many carbs do I want to
inject ahead". The dose is still logged without them, and the meal is logged
when it is eaten, with the carbs it really had. Logging them now would count
them twice, once from now and once with the meal, and start carbs on board
before any food is there. No eat wait is shown or started for it.

Confirmed, the dose is logged as the usual carb-free entry, so insulin on board
counts it as any bolus, and once it is known to be in (the pod confirmed it, or
it was only logged) the same `OpenPreBolus` record the offer leaves is written
for that entry. Everything after that is the offer's path: the next meal's
calculator moves it out of insulin on board and takes it off the whole dose,
links it by `split_of`, the warning comes after 30 min without a meal, and it
lapses after 2 h. A pod dose that fails leaves no record, so nothing is taken
off a meal that never got the insulin.

The switch is not offered for a split dose, which is not given ahead, nor while
another pre-bolus still waits: there is one record, and replacing it would
turn the first dose into plain insulin on board, which the calculator never
takes off a meal's carbs, so the meal would get those units a second time. No
eat timer starts for it: the dose is logged without carbs.

## Ceilings

- Without a fresh location fix (battery saver, location off) there is no offer.
- A routine appears after three matching days with a known place.
- The usual size counts the first entry of a sitting only, so a meal logged in
  several parts is offered too little rather than too much.
- A holiday or a sick day counts as the kind its weekday usually is.
- A new timetable moves a weekday to the other kind only once it holds on half
  of the last 8 occurrences, so for up to a month the offer may follow the old
  one on that weekday.
- A wake-up is the end of the longest sleep of the night. Up for more than
  20 min in the middle of it, and back to sleep for less than the first part,
  reads as an early morning; the wake span keeps such a night from bringing an
  offer, unless the user has got up at that hour before.
- A band taken off ends the sleep in the pulse just like getting up.

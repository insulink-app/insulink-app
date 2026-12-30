# Revising an earlier photographed meal

People often photograph the same food twice in an afternoon: two slices of
toast at noon, two more an hour later, this time with the pack in the picture.
The second photo can show that the first was estimated wrongly. The photo
estimate now says so, and the bolus calculator offers to count the difference
into the dose it is working out.

The server side (which meals the model sees, and what a revision has to pass
before it is answered) is `insulink-api` `docs/MEAL_PHOTO_ESTIMATE.md`. This
file is what the app does with the answer.

## What arrives

The estimate's reply carries `revisions`, mostly empty:

```json
"revisions": [
  {
    "photo_id": "…",
    "time": 1798632000000,
    "name": "Toast",
    "logged_carbs": 48,
    "carbs": 68,
    "reason": "The pack reads 34 g a slice."
  }
]
```

`time` is the meal's `Meal.logKey`. `PhotoRevision.listFromJson` reads the
list; a reply without the field (an older server) reads as none.

## The phone's log decides what was logged

`PhotoRevision.against` looks the meal up in the phone's own log and takes the
carbohydrates logged THERE, not `logged_carbs`. The log may have been edited
since the last sync, and what the phone holds is what the earlier dose was sized
for. A meal the log does not hold is dropped.

## Only what is still to arrive

`pendingCarbs` is the difference times the share of the meal that has not been
absorbed yet, by the same two hours `CarbsOnBoard` assumes for every logged
meal. 20 g more, half an hour after the meal: 15 g.

The rest has already reached the blood. It is in the glucose value the
calculator reads, and with it in the correction. Counting the whole difference
would dose it twice. Once the two hours are over nothing is left, and the note
is not shown.

A meal that had LESS than logged gives a negative number: those carbohydrates
were dosed for and will not come. Counted in, they come off this meal's
carbohydrates, never below zero.

## Nothing counts until it is switched on

`PhotoRevisionNote` sits under the photo's foods, after the absorption note. It
names the meal, what it had instead, the model's reason, and how many grams are
still to arrive. The choice below it starts on "Leave out"; the other side
names its own effect ("Count 15 g in", "Take 15 g off").

Switched on (`PhotoRevisions`):

- the suggested bolus is sized for this meal's carbohydrates plus the pending
  ones (`_dosedCarbs` in `injection_page.dart`). The meal itself is still
  logged with its own carbohydrates only.
- confirming the bolus corrects the earlier meal in the log to the revised
  carbohydrates (`PhotoRevisions.correct`), so carbs on board, the statistics
  and the meal memory go by them from then on. Its insulin is left alone.
- the decision report gains `revision_carbs`.
- the missed-meal warning offers no dose from its button
  (`_warningBolus`). The pending share shrinks by the minute, and the
  notification names only this meal's carbohydrates; a dose that includes an
  earlier meal is confirmed on the page.

Left out, nothing changes in the dose or the log.

Either way the decision report names every revision the estimate brought under
`revisions` (`PhotoRevisions.report`): `meal` (its `Meal.logKey`),
`logged_carbs` (what the phone had logged before any correction), `carbs`,
`pending_carbs` and `counted`. A revision the phone's log could not place
carries `placed: false`. So the account holds the choice that was not taken
too, and the earlier meal's carbohydrates from before the correction.

Removing the photo's last food removes the revisions with it, so none stays
counted without being on screen.

## Limits

- The pending share is read when the page recomputes, like insulin on board.
  A page left open for a long time shows a suggestion a few grams old until
  the next input.
- The two hours are the calculator's general assumption, not this meal's
  absorption. A slow meal has more still to come than the note says, so the
  note errs towards fewer carbohydrates.

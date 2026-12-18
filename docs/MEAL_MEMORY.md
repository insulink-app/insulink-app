# Meal memory

> Not a medical device. The note reports what was measured after an earlier
> meal. It does not suggest a dose, and the calculator does not read it.

When the foods in the bolus calculator resemble a logged meal, a note under them
says when it was eaten, with how many carbs and units, and how glucose went:
the first reading, the peak and when it came, and the lowest value.

Code: `lib/src/injection/meal_memory/`.

Not shown under a photographed meal: there it read like an explanation of where
the estimate came from, which is not what it is.

## What counts as the same meal

`MealMemory`: foods of the same name bring at least 70 % of the carbs in both
meals, and the smaller total is at least 70 % of the larger. Names are compared
without case, so a photographed "Toast" and a scanned "Toast" match, two brands
of it do not. Carbs typed by hand carry no foods and match nothing. The newest
match with usable readings wins.

## What is measured

`MealReaction` follows a meal for three hours, or until the next entry with at
least 10 g carbs. Ending there, instead of skipping such meals, matters: a low
that was treated would otherwise drop out, and the meal would look better than
it was. Nothing is shown for less than 60 minutes or a hole of more than 30
minutes in the readings. The units include the later parts of a split bolus.

## Limits

- The phone's meal log keeps 5000 entries, so the memory reaches back as far as
  those do.
- One meal is an anecdote. Exercise, insulin still active and corrections in
  between are not taken into account.

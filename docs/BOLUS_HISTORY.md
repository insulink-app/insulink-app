# Bolus history

The bolus box on the nutrition page opens a daily history of the bolus
insulin (`NutritionDetailPage`). It used to read the meal log alone, so it
ended where the meal log ends. On an account whose older meals were deleted
by a replace-all sync of an earlier build, the pod's deliveries reach back
further than the meals do: those boluses happened, but no meal tells of them.

## Where the days come from

| Source | Holds | Read |
|---|---|---|
| Meal log (`MealState`) | every bolus logged with a meal, pen or pump | on the phone, up to `MealStore.cap` meals |
| Pump deliveries (`/insulin/delivery/find/?kind=bolus`) | every bolus the pod confirmed | from the account when the page opens, never stored |

`PumpBolusHistory` reads the confirmed boluses (`kind` `bolus`, `confirmed`
not false). An api without the `kind` filter answers with every kind and the
reply is filtered on the phone; an unreachable account reads as no pump
boluses, and the page shows the meal log as before.

## One dose, one count

A pump bolus is added to its day only when no meal carries it. A meal carries
a delivery when the units are the same (within 0.001 U) and the two lie
within 10 minutes of each other. That is the window the api's `MealCopies`
matches a meal to its pod delivery with; here it counts either side, since a
meal's time can be edited a little after the dose went in.

Micro boluses of the loop, priming and cannula volumes are not boluses the
user gave and stay out, as they always did. The pod's own list
(`PodDeliveryLogPage`) is about the current pod and is unchanged.

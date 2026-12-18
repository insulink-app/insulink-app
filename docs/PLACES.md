# Places

The user names the places they are at, each with a radius (Settings, Places).
So far the meal routines use them (`docs/PRE_BOLUS.md`): the settings page shows
the name, and the border decides what counts as the same place.

## A named place (`NamedPlace`)

Name, centre, and a radius of 50 to 1000 m (150 by default). Below 50 m the
jitter of a fix indoors already leaves the circle.

**The border wins over distance.** Two unnamed places are the same within 250 m.
A named one is only the same as itself: what lies outside its circle is
elsewhere, however close, and a campus of 400 m is one place although distance
alone would split it (`GeoPlace.isNear`). Where two overlap, the closer centre
wins.

Names are applied when a history is read (`PlaceHistory.namedBy`) and never
stored in it, so a new name or border also counts for the past.

## Where the places come from (`PlaceHistory`)

The background location log keeps a fixed number of fixes, a few days' worth. It
is folded into stays kept for half a year. A stay's place is the middle of its
fixes, not the first one: that is the doorstep at best, and arriving from two
sides would make two places.

**After an install the history is empty, but the account has every fix.**
`PlaceHistorySource` fetches them once (`GET /location/find/`, megabytes, so with
a long timeout and parsed in an isolate of its own). The service isolate is the
only writer of the history; the settings pages read the same sources and keep
the result to themselves.

**Location all the time is asked for during setup.** The Bluetooth page grants
location only while in use. With that alone the service gets no fixes once the
phone sits in a pocket, so places, the pre-bolus offer and training detection
went blind exactly when they mattered. The onboarding's next page explains why
and asks for "Allow all the time" (`Permission.locationAlways`, which on
Android 11+ opens the app's location setting). Declining it still finishes the
onboarding.

## Suggestions (`PlaceSuggestionFinder`)

Unnamed places with visits of at least half an hour on three days and two hours
in all, the five with the most time. Home is recognised by the nights and comes
with its name filled in.

## Privacy

Names and radii stay on the device. They are not part of the synced settings, so
a reinstall loses them. The editor loads the map section it shows from Esri, like
the route maps (`docs/MAP.md`), which tells Esri that area. Nothing else on these
pages loads a map.

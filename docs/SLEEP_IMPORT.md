# Sleep import from Health Connect

Sleep, resting pulse and breathing rate reach the app through Health Connect,
written there by the Google Health app (Fitbit Air). `GoogleHealthImporter`
re-reads the last 30 days on every import; `GoogleHealthState` folds the result
into the day archive and `GoogleHealthSync` mirrors the whole archive to the
account (full replace).

## When it imports

On a cold start and every resume (`main.dart`), on opening the Sport page and
every 5 min while it is open, and on pull to refresh. Automatic runs share a
15 min throttle (`google_health.last_import`). An import only runs with the app
on screen: Health Connect serves no reads to a background app without
`READ_HEALTH_DATA_IN_BACKGROUND`, which the app does not hold.

## Why sleep used to go missing for days

Reported: sleep sometimes did not show up for several days.

- **A failed read looks like no data.** The `health` plugin catches every
  exception on the native side and answers with an empty list. The merge used to
  replace whole days, so one failed sleep read erased the stored night of every
  day that still got a resting pulse, and the push carried that to the account.
  `GoogleHealthArchiveMerge` now merges per metric: a value only replaces a
  value, never a gap.
- **The account pull overwrote this device.** The cold-start pull let the
  account's day win, so a night whose push had not landed (offline, app closed
  within the 3 s debounce) was replaced by the older copy. The account now only
  fills metrics this device lacks.
- **Runs that read nothing stamped the throttle.** A refresh that met a running
  import, or the Sport page's timer firing in the background, reported success
  and wrote the 15 min stamp, so the next resume skipped its import. A thrown
  import also left `busy` set for the life of the UI isolate, turning every
  later refresh into such a no-op. Both are closed: a busy or backgrounded
  refresh returns false without a stamp, and `busy` is reset in a `finally`.
- **A nap could replace the night's minutes.** Two sessions ending on one day
  now keep the longer one, as the stage timeline already did.

## What still delays sleep

- The Google Health app writes a night into Health Connect only when it syncs
  the band, which can be hours later. The app reads whatever is there on the
  next import; nothing on this side can make it earlier.
- A partial stage read (one of the five stage types failing alone) still
  replaces a complete night with a gappy one: the plugin gives no way to tell a
  failed read from an empty one.
- The account push is fire and forget. A failed one is only repeated by the
  next successful import, so the web panel can lag until the app is opened.

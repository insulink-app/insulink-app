# Health history depth

Every history the Health Connect integration feeds (resting pulse, breathing
rate, sleep, the intraday pulse, steps, distance, calories, weight) reaches back
as far as Health Connect or the account holds it, not one month.

## Where the month came from

| Metric | Horizon before | Now |
|---|---|---|
| Resting pulse, breathing rate, sleep (day archive) | `GoogleHealthImporter` read 30 days; after a reinstall only those came back from Health Connect | regular import still 30 days, the backfill reads the rest once |
| Steps, distance, calories, weight | `HealthImporter` read 90 days | regular import still 90 days, the backfill reads the rest once |
| Intraday pulse (pulse page) | store pruned to the 90 newest days; a day older than that was deleted the moment it was read, so the page showed nothing | store keeps 90 calendar days; an older day is read from Health Connect, else the account |
| Day archive on the account | full replace: a device with a shorter archive deleted every older day | api upserts by date, never deletes (`insulink-api` `docs/REPLACE_ALL_SYNC.md`) |
| Health Connect itself | the "read past data" grant was asked for only when connecting, so whoever connected before it existed never had it | the Google Health page shows a notice with a button while it is missing |
| Custom range picker | five years back | from 2000 |

The range selectors on the detail pages already had "All"; they open on 30
days and are unchanged.

## The "read past data" grant

Without `READ_HEALTH_DATA_HISTORY` Health Connect hides everything older than
30 days before the app's first grant, silently: the read just comes back
empty. `HealthPermissions.request` asks for it after the type grants;
`GoogleHealthImporter.historyReadsMissing` tells whether it is still missing,
and `GoogleHealthAccessNotice` then shows `google_health.access.history` (after
a withdrawn permission, before the background grant). Its button runs the same
connect prompt. On a Health Connect without the feature it counts as present.

## The backfill

`HealthHistoryBackfill` runs from `main.dart`'s `_refreshHealth`, after the
regular metrics and activity imports, so it rides their 15 minute throttle. It
walks backwards in 30 day windows from where the regular window starts. Each
window asks every `HealthHistorySource`: `GoogleHealthState` (day metrics,
merged per metric and uploaded) and `ActivityHistorySource` (activity archive
and weights, `HealthImporter.importHistory`). A second's pause between windows
keeps the Health Connect rate limit and the UI thread (the plugin decodes on
it) out of trouble.

- **Stops** after six windows in a row (half a year) held nothing, or at 2000.
  A longer gap in wearing the band ends the walk there; the account copy is
  unaffected.
- **Resumes**: the cursor (`google_health.backfill_before`) is stored after
  each window. A window whose read threw an error worth retrying (rate limit,
  Health Connect unavailable) stops the pass without moving the cursor, and
  the next refresh reads it again.
- **Only on screen**: Health Connect refuses reads from an app off screen
  without the background grant and answers with nothing, which would count as
  the history running dry. The pass stops when the app leaves the screen.
- **Only with the grant**: while past data is missing the walk would end at
  the 30 day line for good, so it waits for the grant.
- **Once**: `google_health.backfill_done` ends it for good. A reinstall wipes
  secure storage and so walks again, which is what brings the history back.
  On a Health Connect without the history feature the walk ends at its line;
  a later update that adds the feature does not restart it (clear the key).

## Storage

The day archive is one JSON blob in secure storage (`google_health.data`).
With sleep stage timelines a year is roughly 1 MB, written after each import
and backfill window, no longer on each pulse beat: the latest pulse has its own
key. The intraday pulse is ~30 KB a day, and secure storage is read whole at
every start (`readAll`), so it stays capped at 90 calendar days
(`IntradayPulseStore.keepDays`).

`/health/pulse/find/` takes `from`/`to` (epoch ms): the cold start pull asks
only for the kept span, and `HeartRateDaySource` fetches an older day when the
pulse page opens it (Health Connect first). An api without the parameters
answers with the whole curve, which the app trims to the span itself.

## The account pull behind the state's back

`GoogleHealthSync.pull` merges the account's days into storage, not into the
`GoogleHealthState` already in memory. Persisting the copy in memory over it
dropped them again, and the next upload (then still a full replace) deleted
them from the account. `_persist` now folds the stored days under the copy in
memory before it writes, like `SportActivityState.mergeArchive` does.

## Not covered here

- The glucose archive keeps 90 days on the phone (`CgmStore.archiveRetention`);
  the account holds all of it, and a custom analysis window older than that
  is read from there (`docs/GLUCOSE_HISTORY.md`).
- Meals and drinks (5000 each), workouts and trainings (500 each) are capped on
  the phone; their syncs leave the older rows on the account.

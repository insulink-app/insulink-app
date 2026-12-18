# Glucose history depth

The phone keeps 90 days of glucose (`CgmStore.archiveRetention`); the account
holds every reading. The analysis presets (1, 3, 7, 30, 90 days) stay inside
the phone's span. A custom window from the calendar button can start years
back, and used to show nothing for every day the phone had pruned.

## A custom window older than the phone

`CgmController.setStatsCustomRange` asks `AccountGlucoseRange.load` for the
window. When it starts before the phone's oldest day, the window is read from
`/glucose/history/?from=&to=` (epoch ms, both inclusive) and the views redraw
once it arrived. `statsArchive` then lays the phone's readings over the
account's (`mergedWith`), so every analysis view (time in range, averages,
patterns, history) reads the whole window without knowing where it came from.

- **In memory only.** The readings are not written to the archive: the next
  prune would drop them again, and a year of them would bloat the secure
  storage every start reads whole. Picking a preset or a recent window clears
  them.
- **Parsed off the UI thread** (`AccountGlucoseReply` in `Isolate.run`): a
  year is megabytes of JSON.
- **The merge is memoized.** `statsArchive` is read in build by every view
  (`docs/PERFORMANCE.md`), so the merged map is kept until the phone's side of
  the window changes.
- **An older api** without `from`/`to` answers with the whole history; the
  reply is trimmed to the window on the phone, with a 90 s timeout for it.
- **Unreachable account**: the window shows what the phone holds, as before.
- **A window picked over** while its read was on its way is dropped when the
  answer arrives, so it cannot show under the newer window.

## Events

The event log (lows, highs, signal loss, sensor changes) is a count-capped
list on the phone. At 200 it ran out after about two weeks, so a 30 or 90 day
window lost its older lows. It now keeps 1500 (`CgmStore._eventCap`), enough
for the 90 day archive. Events older than that are not read from the account
for a custom window yet.

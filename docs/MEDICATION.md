# Medication

Plan, reminders and intake log for medication other than insulin
(`lib/src/medication/`). It never touches a glucose value, an insulin dose or the
loop, and gives no dosing advice.

Ways in: the "Medication" box (All values, or shown on the overview and the Sport
tab), the overview card while a dose is due, and a tap on a reminder.

## Plan

- A `Medication` holds **phases**: dose, times, first day. A changed dose or time
  opens a new phase instead of rewriting the old one, so past days keep showing
  what was taken then.
- **A change applies from today, or from tomorrow once a dose is noted today**
  (`MedicationSchedule.changeAppliesFrom`). Moving 08:00 to 09:00 after the 08:00
  dose would otherwise leave 09:00 open and ask for the same dose twice.
- The dose is free text ("10 mg", "1 tablet") and never calculated with.
- The start may lie in the past. Doses from before the medication was entered are
  not open, except those up to two hours before, so the one just taken can be
  ticked.
- Stopping keeps the medication and its history. Deleting moves it to the trash;
  its log stays, so restoring brings the history back.
- Not covered: medication taken as needed, or on certain weekdays only.

## Intake log

Planned doses are worked out, not stored. The log only holds answers, keyed by
`<medication id>|<yyyy-MM-dd>|<minute of day>`: taken or skipped, and when. No
answer after the planned time means open, never "missed": the app does not know.
An open dose stays due for four hours, across midnight if need be.

## Reminders

- **Scheduled with Android** (`zonedSchedule`), not posted from the service tick
  like the other notices: they have to arrive with no sensor running.
- One per point in time, for every medication due then. Planned 14 days ahead as
  single moments rather than a daily repeat, because a repeat cannot leave out a
  dose already taken. Every app start, resume and change brings the set in line.
  **An app not opened for 14 days stops reminding.**
- The moment is in the payload, so a changed time zone plans them again.
- `USE_EXACT_ALARM` / `SCHEDULE_EXACT_ALARM` make them come on the minute. Where
  Android refuses, they are inexact. The two receivers in the manifest are needed:
  one shows the reminder, the other sets them again after a reboot or an update.
- Silent mode does not hold them back: Android posts them without asking the app.
- **"Taken" on the notification** runs in the plugin's bare isolate, which has no
  secure storage. It appends to `MedicationTakenInbox`, a plain file, and the app
  books it on its next start or resume. An answer given in the app wins.
- The content is hidden on a lock screen set to hide sensitive content.

## Where it is kept

In secure storage on this phone (`MedicationStore`: `medication.plans`,
`medication.log`) and on the account (`MedicationSync`, `/medication/find/` and
`/medication/sync/`), so a new phone gets the plan, the history and with them the
reminders. A sign-out removes them from the phone like other health data and
leaves the account's copy alone. Deleting the account removes both.

## Sync

- **Every change pushes both, whole**, 3 s after the last one. The account
  replaces its copy. The log's key is split into medication, day and minute on
  the way out and joined again on the way in.
- **A pull replaces the phone's copy** on sign-in and every cold start, then
  `MedicationState` reads the store again and plans the reminders from it.
- **A change the account has not confirmed is never replaced.** It is marked in
  the `SyncLedger`; a pull then merges (same medication or same dose: the phone
  wins) and pushes the union. A medication deleted or a dose opened again while
  unconfirmed comes back once, as with every ledger merge.
- **Nothing is sent before the first successful pull** (`medication.adopted`). A
  fresh install whose pull failed holds only part of what the account has, and
  a replace-all push of that part would delete the rest. The first pull always
  merges. That is also how medications entered before the sync existed, or in
  guest mode, reach the account instead of being wiped by an empty account copy.
- A sign-out wipe is not a change: it cancels a queued push and sends nothing,
  or it would empty the account.

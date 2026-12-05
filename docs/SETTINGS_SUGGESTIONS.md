# Settings suggestions page and the weekly check

Where the two suggestions (`docs/TUNING.md` for the basal profile,
`docs/FACTOR_TUNING.md` for the bolus settings) can be checked any time, and the
weekly note that tells a person there is something to look at.
`lib/src/profile/tuning/`.

> Not a medical device. Every suggestion is advisory and is adopted only by a
> tap of its own; nothing here changes a setting.

## The page

Profile, "Settings suggestions" (`SettingsSuggestionsSection`). It holds the
factor suggestion and the basal suggestion, each with its own "calculate" button,
so a check is always one tap away. The basal profiles are listed above the basal
button because that check answers by adding an inactive profile to the list.
The same two cards stay in the Bolus and Basal sections.

## Per stretch of the day

The correction factor and the carb ratio are time-of-day schedules
(`docs/FACTOR_SCHEDULE.md`), so `FactorCheck` solves them per `DayPeriod`:
night 00 to 06, morning 06 to 11, midday 11 to 17, evening 17 to 24. Fixed, not
taken from the user's schedule, because a flat schedule has no stretches and the
useful question is the classic one, breakfast against dinner. Each stretch uses
only the windows whose dose fell in it, against the schedule's average over its
hours, and adopting a row scales those hours (the drawn shape stays).

A factor that no stretch has enough windows for falls back to one whole-day row.
The insulin duration is one setting and is always solved over every window. The
basal suggestion was per hour already.

## The weekly check

`SettingsCheckReminder` rides the service's watchdog tick. A stamp
(`tuning.checked_at`) keeps it to once every seven days across restarts; the
very first tick only starts the clock. When due it runs both analyses in the
service isolate (`SettingsCheck`, from the same stores the providers sit on,
through `TuningSources`) and posts a notification only when either would offer a
change. So it never announces a proposal the page then does not find, and stays
silent in a week with nothing to say.

| | |
|---|---|
| notification id | 125 |
| channel | `insulink_settings_suggestions`, default importance |
| switch | `settings_suggestions_alert` (on by default, on the page, synced) |
| muted by | the switch, and silent mode "everything" |

A tap opens the page with the factor check already run
(`SettingsSuggestionsTap`, routed in `serviceNotificationAction`, launch case in
`main.dart`). The basal check is not run on open because it writes a profile.

The weekly statistics summary has its own notification (id 120); the two are
deliberately separate and could share one tap router.

## AI suggestions

Not built. The deterministic analysis is the source of every number. See the
PR description for how the API's Claude meal-estimate plumbing could be reused
to phrase a summary of these numbers, which is the only role it could safely
take.

## Tests

`test/profile/factor_check_test.dart` (breakfast and dinner told apart),
`test/profile/settings_check_reminder_test.dart` (once a week, not on the first
tick).

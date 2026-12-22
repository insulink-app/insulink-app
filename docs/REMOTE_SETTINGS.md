# Settings from the account

`ProfileSettings.pull` adopts the account's settings blob on every cold start
and at sign-in. That blob can be written from outside this phone: the web
panel, another phone, or anyone holding a stolen session. It lands in the same
secure storage that holds the pod key, the session tokens and the live
automation mode, so it is not trusted as it comes.

## Only known keys

`ProfileSettings.adopt` takes a key only when `collect` would push it
(plus `language` and `theme`, which `collect` leaves out until picked). Any
other key in the blob is ignored, so the blob can no longer write `pod.ltk`,
`authentication_token`, `pod.loop_mode` or anything else outside the settings.

## Held for confirmation

A key `RemoteSettingsReview` lists is not written when its value differs from
the one in use; it is held under `settings.pending_remote` instead:

| Group | Keys |
|---|---|
| Bolus and basal | correction and carb factor (the single values and the hourly schedules), maximum bolus, insulin duration, basal profiles, the pre-bolus offer (switch, lead, share, snooze, window, the routines switched off), the split suggestion (both switches, fat limit, share at once, duration) |
| Target range | `glucose_target_low`, `glucose_target_high` (the automation aims at their middle) |
| Automation | the three `LoopSettings` limits, every micro-bolus switch and number (`LoopMicroBolusSettings.toggles` and `.thresholds`), the activity-mode settings, `loop_mode_backup` |
| Alarms | the glucose alarm thresholds, `notifications`, `alarm_sound`, each alarm's tone (`alarm_tone_*`, which can be off), `connection_lost_alert`, `sensor_expiry_alert`, `predictive_advisory_alert`, the pod expiry and pod insulin warnings with the number each fires at, silent mode, night mode and its pulse limit, battery saver |
| Fingerprint prompts | every `guard_*` switch |

The rule for a new setting: when it can change how much insulin is given or
offered, or can keep a warning from reaching the user, it goes into
`RemoteSettingsReview._groups`. The card names only the group, so a new key
needs no string of its own.

Adopted directly, on purpose: the eat timer (it only asks to wait with eating,
gives no insulin, and its limits near a low are not settings), the pod's own
confirmation beeps, the half-time, training, band battery, weekly and sleep
notifications, the lock-screen notification, the glucose unit,
the prediction overlay, goals, layouts, language and theme.

`RemoteSettingsCard` (top of the overview) names the groups and asks. Taking
them over needs the fingerprint or device PIN where the phone has one,
regardless of the guard switches, which are among the held settings. Turning
them down pushes this phone's settings back, so the same change is not offered
again on the next start. A held change is wiped by sign-out.

A first sign-in on a new phone therefore asks once: the account's values
differ from the defaults.

## Bounds on read

Whatever was stored, the loaders hold values to their editor's bounds:
`ProfileBolusState.load`, `ProfileGlucoseState.load` (target range),
`LoopLimits.load` (through `LoopSettings`), `BasalProfile.fromJson` (0 to
5 U/h). A confirmed change cannot reach past them either.

## One box after a reinstall

A reinstalled app has several things to pick up at once: the held settings,
the running sensor, the pod on the body and the Google Health connection.
`AccountRestore` (top of the overview) offers them as ONE box from two offers
on, and takes them over in this order: settings (with the fingerprint, as
above), sensor, pod, Google Health. The order is a dose: the pod is sent the
basal profile, which is among the held settings, so nothing else happens when
the user does not confirm them.

"One by one" opens the single boxes, because each has an answer one button
cannot give (the pod is gone, discard the settings, not now). Whatever did not
work out in the bundle, a cancelled Libre scan or a refused permission, shows
as its single box afterwards.

Google Health cannot be restored from the account: Health Connect gives its
permissions to one install. The settings carry only the wish
(`google_health_connected`, `HealthRestoreWish`), which the box turns into the
permission prompt. The Fitbit band itself needs nothing, it is bonded to the
phone and the service finds it by itself.

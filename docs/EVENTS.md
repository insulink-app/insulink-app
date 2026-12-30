# Events

Every warning the app raises, every command the user gives the pump, and every
decision about insulin that did not go to plan is written to the event log and
mirrored to the account's `events` table. A notification is swiped away; the
event stays, on the phone (the last 1000) and on the account (all of them).

## How an event is written

`AccountEventLog.record(type, value:, detail:)` (`lib/src/cgm/account_event_log.dart`)
opens the store, appends, and sends through `EventSync`. It works from the UI
isolate, the service isolate and a notification callback, and it never throws:
it runs next to pump commands and alarms, which a failed log write must not
take down. A send that fails is retried by the service's next `EventSync` run.

- `value` is a whole number: mg/dL for glucose, **hundredths** of a unit (or of
  a unit per hour) for insulin, minutes for durations.
- `detail` is a slug: what kind of alarm, why something stopped.
- On the wire both share the `data` column: the number alone (`62`), the detail
  alone (`occlusion`), both as `value;detail` (`150;60`), or empty.
  `EventSync.encodeData` / `decodeData`, and the panel's `eventParts`.
- A detail may carry **facts** after its slug, the numbers the event was
  decided on: `below_floor,glucose=96,trend=-0.4` (`EventFacts`). Comma
  separated, a part with `=` is a fact, the first part without one the slug. A
  reader that only shows the event takes the slug and ignores the rest. The
  column holds 255 characters, so facts stay short.

Both isolates append to the one log, so `CgmStore.refreshEvents` re-reads it
before every append and every send. Without that, the service's stale copy
overwrote events the UI had written, or never sent them.

**Muting is about the sound, not the record.** Silent mode and the per-warning
settings keep a notification quiet; they do not keep it out of the log. Warnings
that are re-checked on every reading (the forecast, the pod out of reach) are
logged once per episode.

## The types

| Type | Raised by | value | detail |
|------|-----------|-------|--------|
| `glucose_low`, `glucose_low_urgent`, `glucose_high`, `glucose_high_urgent` | glucose alarm | mg/dL | |
| `forecast_low`, `forecast_high` | pre-warning, once per stretch | mg/dL | |
| `signal_loss` | connection lost | | |
| `new_sensor`, `sensor_stopped` | sensor swap | | |
| `sensor_state` | sensor status byte changed | raw byte | `dexcom_g7` / `abbott_libre3` |
| `sensor_stuck` | frozen value | mg/dL | |
| `sensor_expiry_soon` | final 24 h | minutes left | |
| `band_battery_low` | Fitbit Air battery | percent | |
| `bolus_failed` | pod refused a bolus, nothing given | units asked | |
| `bolus_unconfirmed` | no answer, may have been given | units asked | |
| `bolus_stopped` | user stopped a bolus | | |
| `meal_bolus_missing` | photographed meal without bolus | units suggested | carbs g |
| `pre_bolus_offered` | pre-bolus offer ahead of a routine meal (`docs/PRE_BOLUS.md`) | units offered | |
| `pre_bolus_unmatched` | a pre-bolus went in and no meal followed | units given | |
| `eat_wait` | hold off eating (`docs/EAT_TIMER.md`, What is recorded) | minutes to wait | facts only |
| `eat_wait_skipped` | a meal got no wait | | `small_meal`, `no_dose`, `pre_bolus`, `split`, `notification`, `no_reading`, `below_floor`, `falling`, `slow_meal`, `too_short`, with facts |
| `eat_now` | start eating | minutes waited | `early`, `on_time`, with facts |
| `eat_wait_ended` | the timer is gone | minutes since the wait began | `eating`, `unanswered`, `replaced`, with facts |
| `split_bolus_stopped` | delayed bolus abandoned | | `lapsed`, `failed`, `low`, `meal_gone`, `unknown` |
| `split_bolus_cancelled` | user cancelled the rest | | |
| `notification_action_expired` | button tapped after it lapsed | | |
| `notification_action_failed` | button action threw | | |
| `delivery_suspended`, `delivery_resumed` | user | | |
| `basal_profile_sent` | user, or the automation switch putting the schedule back | | |
| `temp_basal_set` | user | U/h | minutes |
| `temp_basal_cancelled` | user | | |
| `pod_alerts_silenced`, `pod_deactivated`, `pod_forgotten` | user | | |
| `pump_command_failed`, `pump_command_unconfirmed` | a user command above did not go through | | that command's type |
| `pod_expiry_soon` | pod life below threshold | minutes left | |
| `pod_expired` | pod life over | | |
| `pod_reservoir_low` | reservoir below threshold | units left | |
| `pod_alarm` | pod alarmed, delivery stopped | | `PodAlarmKind` name |
| `pod_delivery_stopped` | pod stopped on its own | | |
| `pod_unreachable` | no contact for 45 min, once per stretch | minutes | |
| `loop_mode` | automation switched by the user | | `off`, `engaged` |
| `loop_blocked` | switching on refused | | `no_pod`, `no_schedule`, `limits` |
| `loop_stopped` | automation stopped itself | | `PodLoopStop.localeKey` |
| `silent_mode` | silent mode changed, its window lapsing included | | `off`, `tones`, `all` |

Pump commands are logged in `PodController._withSession`, the one place every
user command passes through, so success and failure cannot drift apart. The
automation's own five-minute decisions are not events: they go to the account
as the loop journal (`docs/LOOP.md`).

## Adding a type

Log it with `AccountEventLog`, add its label under `analysis.events.type` in both
app locales and `events.type_<type>` in both panel locales, give it a style in
`event_style.dart`, its line in `event_detail_text.dart` and the panel's
`event-detail.ts` when it carries a value or detail, and a row here.

## Not logged, on purpose

The developer log, the sleep and weekly summaries, the sensor halftime reminder
and a detected training (the training itself syncs). Settings sync as their
current state; there is no history of who changed what when.

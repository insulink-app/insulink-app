# AI suggestions

"Ask AI" at the foot of the settings suggestions page
(`lib/src/profile/tuning/ai/`). It sends the deterministic analysis to the
user's own Insulink server, which asks Anthropic's Claude model for a short
summary and advisory suggestions (the server side lives in `insulink-api`).

> Not a medical device. The answer is shown as advisory cards and nothing is
> applied without a tap. A carb ratio or correction factor card whose number
> passed `AiSuggestionCheck` carries its own "Adopt" button
> (`AiSuggestionAdopter`): it scales that stretch of the day to the proposal,
> exactly like adopting a computed suggestion. The answer is split in two:
> "Suggestions" are the ones with a number to take over, one panel per
> setting: its name, for basal, carb ratio and correction factor a 24 hour
> chart of all of them (`AiSettingHeader`), then each suggestion under its
> stretch of the day with its own button; "Notes" are everything else (the
> target, unknown stretches, general remarks) as quiet lines with a lightbulb
> and no panel (`AiHintRow`), opening the editor where there is one.

## Consent

One consent for every AI feature (the settings review and the data chat), on
this phone (`AiConsent`, `ai_suggestions_consent`, deliberately not synced).
Until accepted, `AiConsentPrompt` says what leaves the phone and to whom, with
a single Accept button in place of the feature's own button. Once accepted it
is not shown again: no switch to flip on every visit.

## Request

`POST /v1/settings/ai_suggestions`, built by `AiSuggestionRequest`:

| Key | Holds |
|---|---|
| `locale` | the app language |
| `settings` | `basal`, `carb_ratio`, `correction_factor` (24 hourly values each), `target` (`low`, `high`), `insulin_duration_h` |
| `stats` | per block (`night` 0 to 6, `morning` 6 to 11, `midday` 11 to 17, `evening` 17 to 24): `mean_mgdl`, `tir`/`tbr`/`tar` (percent, 70 to 180), `lows` (episodes), `post_meal_rise_mgdl` (peak within 2 h), `corrections` (`count`, `mean_drop_per_unit_mgdl`), `samples` |
| `deterministic` | the basal suggestion per hour and the factor suggestions per block (`setting`, `block`, `current`, `suggested`, `samples`, `measured`) |
| `raw` | every reading and meal of the stored history (`AiRawData`): `glucose_mgdl` on a 5 minute grid from `detail_start_local` for the last 30 days, `hourly_mgdl` (hourly means) from `start_local` for anything older, and `meals` (`minute` since `start_local`, `carbs_g`, `bolus_u`). A slot without a reading is null. The coarse older part keeps 90 days at about 45 KB instead of 130 KB, well under the api's 256 KB |

Statistics over the same history as the suggestions: all of it the archive
holds (`TuningSources`). No meal
names, photos or identities.

## Reply

`{ "summary", "suggestions": [ { "setting", "block", "current", "proposed", "reason" } ] }`,
`setting` one of `basal`, `carb_ratio`, `correction_factor`, `target`, `other`.
Values may be numbers or text.

## Checking the answer

The api (insulink-api `docs/SETTINGS_AI_SUGGESTIONS.md`) holds `proposed` to 20 %
of the `current` the MODEL reported; it cannot recompute the value in use. So
`AiSuggestionCheck` does: for `basal`, `carb_ratio` and `correction_factor` it
averages the schedule over the suggestion's block (the whole day without one).
A `current` more than 5 % off that loses its number and the card shows the real
value with a note; otherwise the proposal is held to 20 % of the real value,
with a note when that cut it. `target` and `other` keep only their reason.

## Waiting and failing

The model runs up to two minutes; the client waits 150 s
(`HttpAiSuggestionClient.timeout`). The body is built on a background isolate
(`AiSuggestionRequest.detached`, `Isolate.run`) after the waiting animation has
drawn its first frame: over 90 days of readings, building it on the UI thread
held that frame back and the button seemed to hang. While it runs the review
shows the basal profile in use as faint bars with a reading head passing over
the hours (`AiProfileScan`, the same bars the answer's chart draws), and
below it `AiThinking`: a sparkle
turning a quarter per cycle (a four-pointed star lands on itself, so the loop
has no seam) and a status line with a band of the accent running across it;
after 20 s the line says a longer wait is normal. The run can be cancelled (the
request's abort trigger). The result fades and lifts in (`AiAppear`); in the
chat a fresh answer is written out word by word in at most 1.4 s
(`AiRevealText`). All of it stands still under the system's "remove
animations". No reply is "timeout"; the
api's codes map to `invalid` (1700, bad or over 256 KB), `unavailable` (1701)
and `limit` (1702, five per user per 24 h), each with its own message.

## Tests

`test/profile/ai_suggestions_test.dart`: the request shape, and the client
against `FakeHttp`.

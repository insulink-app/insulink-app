# AI data chat

A chat page (`lib/src/ai_chat/`) where the user asks the model free questions
about all of their values. Opened from the small sparkle button in the bottom right corner of the settings page (`AiChatFab`). The server side is `POST /v1/ai/chat` (insulink-api
`docs/AI_DATA_CHAT.md`); the model runs on the api's claude-runner, like the
settings review (`docs/AI_SUGGESTIONS.md`).

## What is sent

Only after the user accepted the one AI consent (`AiConsent`, see
`docs/AI_SUGGESTIONS.md`, "Consent"). With every question:

- `messages`: the whole conversation so far, ending in the new question. It
  lives in the page's state only and is gone when the page closes.
- `data` (`AiChatContext`), rebuilt for every question:
  - `days`: one row per local day over the last three years
    (`AiChatSources.history`) with whatever was recorded: glucose mean, min,
    max, time in, below and above 70 to 180 mg/dL, carbohydrates, bolus and meal
    count, steps and active calories, workouts, sleep minutes, resting pulse,
    respiratory rate, weight.
  - `glucose_by_hour`: mean glucose per local hour of the day.
  - `hba1c`: every lab result.
  - `therapy`: the settings review's body without its locale: the settings,
    per block statistics, the rule-based suggestions and the last 30 days of
    glucose on a 5 minute grid plus meals (`AiRawData`).

Numbers only: no meal names, photos or identities. Three years stay far below
the api's 512 KB limit.

## Waiting

The summary is gathered after the waiting animation has drawn its first frame
and built on a background isolate (`AiChatRequest.body`); on the UI thread it
held that frame back. `AiChatWaiting` stands where the answer will: the last 24
hours of the user's glucose as a faint line with a light gliding along it
(`AiGlucoseTrace`), above the same `AiThinking` line as the settings review.
Under 12 readings only that line shows; under "remove animations" all stands
still.

## Errors

The same four failures as the settings review (`AiSuggestionFailure`), with
chat wording under `ai_chat.error.*`: `1800` invalid, `1801` unavailable,
`1802` the day's 30 answers are used up, no reply in 150 s is a timeout.

Not a medical device: the page's head says that answers can be wrong and
must never decide a dose or a therapy change.

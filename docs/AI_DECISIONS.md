# Reporting what became of an AI judgement

The api writes every AI judgement into a log before it answers it
(`insulink-api` `docs/AI_DECISIONS.md`): what the model said, which model and
prompt, every run. What the app then DID with it only the app knows, so it
reports that back with `AiDecisionReport` (`POST /v1/ai/decisions/outcome/`).
The server adds each report to the judgement's row.

| Judgement | Reported when | Outcome | Values |
|---|---|---|---|
| Photo estimate (`PhotoDecision`) | the meal is confirmed | about the split: `automatic` (switched itself on), `accepted` (by hand, the model's shares), `changed` (other shares, or a split the model did not advise), `discarded` (advised, left off) | `carbs` dosed for, `estimated_carbs`, `split`, `now_percent`, `over_minutes` |
| Settings review (`AiSuggestionTile`) | a suggestion is adopted | `accepted`, or `changed` when the check held the value back | `setting`, `block`, `adopted`, `proposed` |

The id is the `photo_id` for a photo and the reply's `decision_id` for a
review. A photo estimate that never becomes a confirmed meal, and a suggestion
never adopted, send nothing: their rows stay without an outcome.

A report is sent once, with the request layer's own retries. Made offline it
is lost; the dose and the split still reach the account with the meal. The
report says what the calculator was set to at the confirmation, not whether
the pod then delivered it.

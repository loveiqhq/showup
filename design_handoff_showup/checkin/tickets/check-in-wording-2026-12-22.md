# Check-In wording, Philipp's answer (22 Dec 2026)

Philipp's reply to the list of leftover "check in" wording that Esma sent him for SHOWUP-216 (point 3 of `date/tickets/03-addendum-1-comment-2.md`). Recorded word for word. It supersedes the "kept as drawn: `Check-in`" decision in `00-epic.md` and `01-intro.md`.

## Reply: "check in" (22 Dec)

**Date 08 no-show sentence:** no change. The new Date 08 ticket removes that screen (ScreenNoShowClosed).

**Check-In (48hrs availability).** The name stays. Always write Check-In / Check-Ins, never "Check-in", and don't use the verb "check in". Changes:

| Where | New |
|---|---|
| Check-In header | `Check-In` |
| Close button (screen reader) | `Close Check-In` (unchanged) |
| Intro headline | `Check-In to be dated soon.` |
| Intro button | `Check-In for a date` |
| Search tab before the first Check-In | `Check-In to start dating.` |
| Last step, save error | `Couldn't save your Check-In. Check your connection and try again.` |
| Push "Still up for meeting?" | `Your availability is about to end. Do a new Check-In to stay visible.` · DE: `Deine Verfügbarkeit endet bald. Mach einen neuen Check-In, um sichtbar zu bleiben.` |
| Tutorial "Match on availability", row 1 | `Visible only when you're free to date: do a Check-In with the times you're free to meet` |
| Likes, closed like | unchanged |
| Likes, sorry message | unchanged |
| Search, Not now | unchanged |

**Server errors.** Please tell me which feature each one belongs to:

- If it's the old date check-in ("meeting location … required to check in", "cancel your own check-in", possibly "Check-in not found"), remove it together with that endpoint, since I'm here replaces it.
- If it's Check-In (availability), write it as Check-In, e.g. `No such Check-In window` (unchanged).
- Users shouldn't see any server error text directly. The app shows its own error copy.

## How it was applied

- Tutorial row 1 keeps its two parts: the bold rule `Visible only when you’re free to date` and the line `do a Check-In with the times you’re free to meet`. The apostrophes are curly, as in the rest of the row.
- The three server errors all belong to the availability Check-In: its original API `POST /me/check-ins`, `GET /me/check-ins/active` and `POST /me/check-ins/:id/cancel`, whose `check_ins` rows the 48hrs flow's commit also writes. None belongs to the retired date check-in. So they now read `A meeting location (latitude and longitude) is required for a Check-In`, `Check-In not found` and `You can only cancel your own Check-In`. Neither app calls these three endpoints any more; the flow uses `/check-in`, `/check-in/intro-passed`, `/check-in/answers` and `/check-in/commit`.

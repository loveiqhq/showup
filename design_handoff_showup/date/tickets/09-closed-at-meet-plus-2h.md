# [Date 09] Closed at meet + 2 h — when nobody ends the date

**Parent:** [Epic] 07a Match & date confirmation — proof rework (8 Dec 2026) · **Type:** Story · **Priority:** High — with 08 and 12 in the epic's build order
**Replaces:** [Date 09] Your date has ended: the +2 h switch to the review (17 Nov 2026) — **retired**. One screen for everyone becomes one screen with five cases.
**Blocked by:** Date 03 (I'm here state, `met`) · Date 06 (the end endpoint, the ended state, per-date serialisation) · Date 07 (`ProofOutcome`, `proofRow`)
**Blocks:** flow 10 (the reviews opened here)
**Attachments:** `09-closed-at-meet-plus-2h-spec-sheet.png` (frames A–E · callouts ①–⑦; violet = flow 10's review)

📎 **Reference implementation:** `design_handoff_showup/date/screen-auto-closed-reference.jsx`. Load `screen-imhere-reference.jsx` (03) and `screen-cancel-my-date-reference.jsx` (07) first.
Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css` · Rules: **`design_handoff_showup/showup-proof-rules.md` §6 — Nobody ends it**
**Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing · on whether a date counts or is confirmed, `showup-proof-rules.md` wins over everything.

## Description

If nobody ends, cancels or calls off the date, the server closes it **2 hours after the latest agreed meet time**. Each person then sees **"Your date has ended."** with what the date counts as for them and where to go next — decided by the **facts**: who tapped I'm here, and whether they met for a fact.

**Five cases, one screen** (`ScreenDateAutoClosed kase=…`, sample date 19:00 → closed 21:00):

| | Case (your facts) | You count | {name} counts | Your next step |
|---|---|---|---|---|
| A `met` | met for a fact (code scan or "{name} is here") | ✓ | ✓ | **met review** |
| B `both` | both tapped I'm here, no scan | ✓ | ✓ | review opens with **Did you meet {name}?** |
| C `you` | only you tapped | ✓ | ✗ — ✓ if your review says you met | review opens with **Did you meet {name}?** — **your Yes confirms {name}** |
| D `other` | only {name} tapped | ✗ — ✓ if {name}'s review says you met | ✓ | **no review**, Search open |
| E `none` | nobody tapped | ✗ | ✗ | **no review**, Search open |

C and D are the two sides of the same date; A, B and E are the same for both people.

## Decided before build (4 – 15 Dec 2026)

- **Facts decide, not claims.** No case asks anyone whether the *other* was there, except the person who was proven there (C).
- **Nobody tapped → no review at all** (7 Dec). Deliberately no mutual "was the other there?": with no fact, two accounts could confirm each other without meeting.
- **Only one tapped → that person's Yes confirms the other** (7 Dec): a positive statement from someone proven there.
- **The other person (D) never gets a review or a later screen** (15 Dec). If {name}'s review says you met, the ✓ is written silently and shows up later in the Show-up Rate (flow 11 designs the delay).
- **Title is always "Your date has ended."** (15 Dec) — also in C: you may have met.
- **Until flow 10 ships** (epic rule): A–C's CTA reads **Find your next date**, the review rows are replaced by **Search is open again.**, and Search opens.

## Retire — remove from the build

- The single **"normal review for everyone"** screen of 17 Nov and its copy.
- The **check-in edge cases** (guard open, done sheet, Undo) — check-in no longer exists.
- Moving the close on a **place change** — places never change.
- "Thanks for waiting." as a title · the later "{name} confirmed you met" screen (15 Dec).

## Layout — read this before building

- **One full screen on `ProofOutcome`** (Date 07): hero (clock badge) → rows → flex spacer → one CTA. `kase` picks the rows, tone (A–C lilac, D–E blush) and CTA. No back, no TabBar.
- **Replaces whatever is open** at the close — the Date screen, the chat, any I'm here sheet, the scanner, the time picker. Never a sheet over them.

## What is not ours

- **The reviews** — flow 10 (the met review, the Did you meet? review; C's Yes confirming {name} is stored by flow 10's review submit).
- **The Show-up Rate** showing a later ✓ — flow 11.
- **Push copy** — notifications pass.

## Copy — final strings

`{name}` is the other person's first name. `{meet}` is the latest agreed meet time.

**All cases (①):** title `Your date has ended.` · body `We closed your date with {name} automatically, 2 hours after the meet time ({meet}).`
**A (②):** rows `You and {name} met. Tell us how your time together was.` · `Once the review is done, you're free to search for your next date.` · CTA `Proceed to review`
**B (③):** rows `You both tapped I'm here. Tell us in the review whether you met.` · `Once the review is done, you're free to search for your next date.` · CTA `Proceed to review`
**C (④):** rows `Your I'm here stays — this date counts as confirmed for you.` · `Did you meet {name}? Tell us in the review — if you did, {name}'s date counts as confirmed too.` · `Once the review is done, you're free to search for your next date.` · CTA `Proceed to review`
**D (⑤):** row `You didn't tap I'm here, so this date counts as not confirmed — unless {name} confirms in the review that you met.` · `Search is open again.` · CTA `Find your next date`
**E (⑥):** row `You didn't tap I'm here, so this date counts as not confirmed.` · `Search is open again.` · CTA `Find your next date`
**Until flow 10 ships (⑦):** A–C — the review rows become `Search is open again.` and the CTA `Find your next date`.

## Behaviour

**The close (server)**
- When a date is created, schedule one job at **latest agreed meet time + 2 h**. An agreed time change (Date 05) **moves** it; a pending suggestion moves nothing.
- Any end, cancel or call-off (Date 06, 07, 11, 12) **cancels** the job.
- When it runs, it re-checks inside the same per-date serialisation as Date 06. Still active → state **ended**, `end_reason timed_out`, and per person the case from the facts (A–E). Already ended → does nothing, fires nothing. **Idempotent** — a retry never closes twice.
- From now on the server refuses I'm here, scans, "{name} is here", End date, Report, Cancel my date and call-off requests for this date.

**The screen (client)**
- Shown **live** if the app is open (realtime), else on the next open or from the push — always from the server state, never a cached Date screen. Open sheets, the scanner, pickers and the chat close; an unsent chat draft is discarded.
- A–C: `Proceed to review` → flow 10. Search, Likes and Instant stay blocked until that review is sent (epic rule 5). Every app open returns here until then.
- D, E: `Find your next date` → Search, open at once.
- **A late action** that reaches the server after the close (a scan, End date, cancel): the server answers *already ended*; the client shows this screen, **no error box**.

**Later confirmation (D's person)** — when {name}'s review (C) says you met, flow 10's submit writes your ✓. Nothing is shown to you now; it appears in your Show-up Rate (flow 11).

## Data stored

- On the date: `end_reason timed_out`, the end time, both people's I'm here and `met_confirmed` at the close.
- Per person: the case (A–E) and whether a review is pending — read by the client and flow 10.
- I'm here records, chat and suggestions are kept as they are.

## Build inventory

- **Client:** `ScreenDateAutoClosed` (five cases) on `ProofOutcome`; the live switch; routing to flow 10 or Search; the "already ended" handling without error.
- **Server:** the job (schedule, move on agreed change, cancel on any end, idempotent run), the case per person, refusing late actions, realtime notice, push trigger.
- **Remove:** everything under *Retire*.

## Acceptance criteria

- [ ] With nobody ending the date, both phones show "Your date has ended." at meet + 2 h — live if the app is open
- [ ] Each of the five cases shows its rows and CTA to the right person; C and D appear on the two phones of the same date
- [ ] A opens the met review; B and C open the Did you meet? review; D and E go straight to Search
- [ ] D's person never gets a review or another screen for this date, also after {name}'s review says Yes
- [ ] An agreed time change moves the close; a pending suggestion doesn't; any end / cancel / call-off cancels it
- [ ] A scan, End date or cancel arriving after the close shows this screen and no error
- [ ] The job closes a date once, also after a retry
- [ ] Until flow 10 ships, no "Proceed to review" is visible and Search opens from every case
- [ ] No pronoun in any string; copy matches the strings above exactly
- [ ] **Evidence of done:** screenshots of **A–E** at **375 × 667, 390 × 844 and 430 × 932** — 15 images. Plus one recording on two phones: only one taps I'm here → wait for meet + 2 h with both apps open → one phone switches to C, the other to D.

## Tracking

Registry **1.4.50 → 1.4.51** (in the attachment, `tracking/`). No new events.

| What | Event | Payload |
|---|---|---|
| The close (server) | `date_ended` | `end_reason timed_out` (§43), `entry auto_switch` (§45), `checked_in_count`, `met_confirmed`, `minutes_vs_start`; no `ender_checked_in` / `partner_checked_in` |
| Screen shown | `screen_viewed` | `screen_id: "date_timed_out"` (§11 respecified — one id, five cases) |

- `date_ended` fires **once per date**, from the job, only when it actually closed the date.
- `screen_viewed` fires each time the screen is shown. CTAs fire nothing — flow 10's or Search's `screen_viewed` with `referrer_screen_id: "date_timed_out"` measures them.
- **Must not fire:** `date_ended` from a client · `date_cancelled` · `date_called_off` · any I'm here event for an action refused after the close.
- **Never in a payload:** {name}'s user ID, coordinates, free text.

**Tracking acceptance criteria**
- [ ] One `date_ended` (`timed_out`, `auto_switch`) per closed date, with `checked_in_count` and `met_confirmed`
- [ ] Both phones fire `screen_viewed` `date_timed_out`

## Out of scope

The reviews (flow 10) · the Show-up Rate and how a later ✓ appears (flow 11) · End date / Report (06) · push copy (notifications pass).

## Dependencies

- **Before:** Date 03 · Date 06 · Date 07 (`ProofOutcome`).
- **After:** flow 10 opens the reviews and writes C's confirmation of {name} · flow 11 shows it.

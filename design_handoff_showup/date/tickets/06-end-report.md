# [Date 06] End date and report a problem — every way one person ends the date

**Parent:** [Epic] 07a Match & date confirmation — proof rework (8 Dec 2026) · **Type:** Story · **Priority:** Highest — third in the epic's build order (with 07 and 11)
**Replaces:** [Date 06] End date and report a problem (17 Nov 2026) — **retired**. Rebuild the sheets from the reference file; most of the old gate and claim logic is removed, not adapted (see *Retire*).
**Blocked by:** Date 03 (I'm here: `useImHere`, `met`, `ImHereFirstSheet`, the date status bar) · Date 01 update (the footer switch)
**Blocks:** Date 08 (what the other side sees — reads this story's end) · Date 09 (an end here cancels the + 2 h close)
**Attachments:** `06-end-report-spec-sheet.png` (frames A–L · callouts ①–⑫; violet = another story's UI, red = failure state)

📎 **Reference implementation:** `design_handoff_showup/date/screen-end-report-reference.jsx` — the code that renders the attached spec sheet. Read values from it rather than measuring the PNG. Load `screen-imhere-reference.jsx` (Date 03) and `screen-date-reference.jsx` (Date 01) first; this file's `DateStatusBar` supersedes Date 03's copy.
Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css` · Rules: **`design_handoff_showup/showup-proof-rules.md` §6**
**Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing · on whether a date counts or is confirmed, `showup-proof-rules.md` wins over everything.

## Description

One person ends the date from the Date screen. Two sheets lead there:

- **End date** — on the date status bar, after your own I'm here, **from the meet time**. If the two met for a fact, it goes straight to *Thanks for showing up*. Otherwise it asks **Did you meet {name}?** — Yes or No.
- **Report a problem** — the entry card on the Date screen: *My date isn't showing up* or *I don't feel comfortable*. Once the two met for a fact, only *I don't feel comfortable*.

Three endings: **met** · **{name} didn't show up** (from meet + 10) · **I don't feel comfortable**. Each one closes the date for **both** people. This story stores the end with the facts at that moment; what each person counts and sees next follows `showup-proof-rules.md` §6 and the epic's *Every ending* table. **Nothing here removes anyone's ✓** (rule 5: a positive statement helps, nothing hurts).

**Twelve frames, one ticket** (sample date 19:00; real values from the date payload):

| | Frame | When | Kit props (`ScreenMatchCoord`) |
|---|---|---|---|
| A | End date disabled | after your I'm here, before the meet time | `coordOpen hereState="you" hereWindow="open"` |
| B | Did you meet {name}? | End date from the meet time, not met for a fact | `coordOpen clock="19:04" initialWrapOpen` |
| C | Thanks for showing up | B → Yes | `… wrapStep="met"` |
| D | Met for a fact | End date after a scan or "{name} is here" | `coordOpen clock="19:04" hereState="both" metConfirmed initialWrapOpen` |
| E | Not here yet? — before meet + 10 | B → No, or Report → not showing up | `coordOpen clock="19:04" initialWrapOpen wrapStep="waiting"` |
| F | Not here yet? — from meet + 10 | same, from meet + 10 | `coordOpen pastMeet initialWrapOpen wrapStep="waiting"` |
| G | Thanks for waiting | F → end | `coordOpen pastMeet initialWrapOpen wrapStep="noshow"` |
| H | End didn't go through | any end request failed | `… wrapStep="noshow" endError` |
| I | Report a problem | entry card | `coordOpen initialReportOpen` |
| J | Report — met for a fact | entry card after a scan or "{name} is here" | `coordOpen hereState="both" metConfirmed hereWindow="open" initialReportOpen` |
| K | Tap I'm here first | either report option, no own I'm here yet | `coordOpen checkInFlow initialReportOpen reportStep="waiting"` — **Date 03's sheet** |
| L | I don't feel comfortable | I → option, own I'm here | `coordOpen initialReportOpen reportStep="uncomfortable"` |

Report → *My date isn't showing up* renders E / F / G exactly as End date does — same components, no own frames.

## Decided before build (27 Nov – 9 Dec 2026)

- **End date needs your own I'm here** (being confirmed by {name} counts). There is no check-in gate any more — before your I'm here the footer is the I'm here bar and has no End date.
- **End date works from the meet time** (9 Dec 2026). Before it, the button on the date status bar is disabled and reads `From {meet}`.
- **Met for a fact** (code scan or "{name} is here") → no *Did you meet?*; End date opens on *Thanks for showing up*. Report shows only *I don't feel comfortable*.
- **Yes, we met** ends the date as met and **confirms {name}**, whether or not {name} tapped I'm here.
- **No / My date isn't showing up** ends only from **meet + 10** (6 Dec 2026). Thanks for waiting → **End date, no review**; your I'm here stays; Search opens again.
- **I don't feel comfortable** needs your own I'm here (Report shows *Tap I'm here first* before it — kept on 9 Dec 2026; before the window the way out is Cancel my date). Head out now ends the date; you → the reporter's form; {name} → only *Tell us your side*. The two never match again. **The date counts as confirmed for both** (14 Dec 2026 — feeling uncomfortable with {name} means they met).
- **Stay for now** stores an internal flag; the date goes on.
- **No pronouns in copy.** The old sub `They're not here yet …` is now `{name} isn't here yet …`.
- **Parked, not built:** *I'm in danger* and *Something else* — both stay out of the menu.

## Retire — remove from the build

- **How did it go?** (`We met — date is finished` / `My date isn't showing up`) and its note about Cancel this date and no-shows.
- The **check-in gate** in both sheets (`useArrivedGate`, Not yet / Yes, I've arrived / Undo, the gate `note`), and the rule "We met needs no check-in".
- The **End date link** under the Check-in bar.
- The no-show end **at the meet time** → now meet + 10.
- The **four-line wait guide** → one line.
- Every **Show-up Rate promise** in G and the discomfort step ("won't lower your Show-up Rate", "No penalty to you …").
- Thanks for waiting's **End date and review** → `End date`, no review.
- The **Date 08 choice by `end_reason` alone** (17 Nov) — the other side's screen now follows the facts (Date 08 rebuild).
- Events and values listed under *Tracking*.

## Layout — read this before building

- **Sheets over the Date screen.** Every step is a `ModalShell` bottom sheet, height from content. Steps replace each other inside the sheet; Back goes one step up. Never a separate screen.
- **One copy each:** `NoShowGuide`, `NoShowConfirm`, `UncomfortableStep`, `EndErrorBox`, `WrapConfirm`. `DateWrapSheet` and `ReportProblemSheet` both render them. A second copy is a bug.
- **The error box (⑧)** sits between the content and the CTA. Buttons keep their order, size and label.
- **On 375 × 667** the sheets scroll inside; the CTAs stay reachable. No absolute Y positioning.

## What is not ours

- **The date status bar's look** and *Tap I'm here first* (K) — Date 03. This story wires End date and the `endFrom` state.
- **What {name} sees** after an end — Date 08.
- **The reviews** — flow 10: the met review, the *Did you meet?* review, *Tell us your side*, the reporter's form.
- **Status bar and home indicator** are mocks; anchor to the safe-area insets.

## Copy — final strings

`{name}` is the match's first name. `{meet}` is the latest **agreed** meet time.

**A · Date status bar, before the meet time:** button `From {meet}` (disabled, clock icon). From the meet time: `End date`.

**B · Did you meet {name}?:** `Did you meet {name}?` · `Yes, we met` / `End the date, then a short review.` · `No, we didn't meet` / `{name} isn't here, or you couldn't find each other.` · `Cancel`

**C / D · Thanks for showing up:** `Thanks for showing up` · `You are wonderful for showing up to {name}.` `We hope you had a great time together.` · What happens next: `Please review your date now.` · `Search for new dates resumes after the review.` · `End date and review` · `Cancel`

**E / F · Not here yet?:** `Back` · `Not here yet?` · `Give it 10 minutes and message {name} — a quick “on my way?” clears up most late arrivals.` · `Message {name}` · before meet + 10 `You can end the date from {meet + 10}` (disabled) · from meet + 10 `It’s been 10+ minutes — end date`

**G · Thanks for waiting:** `Thanks for waiting` · `You gave {name} time. This date counts as confirmed for you.` · What happens next: `Your I’m here stays — nothing changes that.` · `Search is open again — no review needed.` · `End date` · `Back`

**H · End failed:** `Couldn't end the date. Check your connection and try again.`

**I / J · Report a problem:** entry card `Report a problem` `If you feel unsafe or uncomfortable, let us know.` (as built) · sheet `Report a problem` · `Everything here is confidential. We've got you.` · `My date isn't showing up` / **`{name} isn't here yet — here's what to do and how the wait works.`** · `I don't feel comfortable` / `If you don't feel comfortable in the situation - head out now. That's ok!` · `Cancel`

**K · Tap I'm here first:** Date 03's strings (`Tap I'm here first.` · `So we know you made it to the meeting point.` / outside the window `I'm here opens at {meet − 10}.` · `I'm here` · `Not now`).

**L · I don't feel comfortable:** `Back` · `We're sorry to hear that.` · `You don't have to explain a thing — you're free to head out now.` · What happens next: `Head out whenever you're ready — no need to say goodbye.` · `Review your date next. What you tell us stays confidential.` · `Head out now` · `Stay for now`

**Until flow 10 ships** (epic rule): C / D's CTA reads `End date` and the two review lines are hidden; L's `Review your date next …` line is hidden. Everything else as above.

## Behaviour

**Entry points**
- **End date** on the date status bar (after your own I'm here). Disabled before the meet time (A); re-evaluate on open and when the clock passes the meet time while the screen is open. From the meet time it opens **D** if met for a fact, else **B**.
- **Report a problem** card on the Date screen opens **I** (or **J** if met for a fact). Available the whole time the date is active.
- `Cancel`, the scrim or a swipe-down closes a sheet; **nothing is stored**.

**B · Did you meet {name}?**
- `Yes, we met` → C.
- `No, we didn't meet` → E / F.

**C / D · Thanks for showing up**
- `End date and review` ends the date (`end_reason met`). **Your Yes confirms {name}** if {name} wasn't confirmed yet. You → the met review (flow 10). {name} → Date 08 (met for a fact: met review · otherwise *"{name} ended the date, stating you both have met"* → the *Did you meet?* review).
- `Cancel` → B (from C) or closes the sheet (D).

**E / F · Not here yet?** (from B → No, or Report → *My date isn't showing up*)
- `Message {name}` closes the sheet and opens the chat (Date 02). The chat is always open by now (it opens at meet − 1:30).
- The end button is **disabled before meet + 10** and shows `You can end the date from {meet + 10}`. From meet + 10 it reads `It’s been 10+ minutes — end date` and opens G. Re-evaluate on open and when the clock passes meet + 10.
- `Back` → B or I.

**G · Thanks for waiting**
- `End date` ends the date (`end_reason partner_no_show`). You stay confirmed; **no review**; Search, Likes and Instant open again. {name} → Date 08 (not confirmed · or, if {name} had tapped I'm here, ✓ stays and *"{name} ended the date — you didn't find each other"*, no review).
- `Back` → E / F.

**I / J · Report a problem**
- `My date isn't showing up` → no own I'm here: K · else E / F / G as above. **Not offered** once met for a fact (J).
- `I don't feel comfortable` → no own I'm here: K · else L.

**K · Tap I'm here first** (Date 03's sheet) — `I'm here` (inside the window) closes the sheet and starts Date 03's I'm here; `Not now` → the menu. Nothing is ended.

**L · I don't feel comfortable**
- `Head out now` ends the date (`end_reason uncomfortable`). It works as soon as you have your own I'm here — it is not held back to the meet time. You → the reporter's form (flow 10). {name} → Date 08 → only *Tell us your side* (required). The two never match again. **Both are confirmed** (14 Dec 2026): the report means they met, so it confirms {name} like Yes, we met does.
- `Stay for now` stores an internal discomfort flag against the date, closes the sheet, the date goes on. Each tap stores one more flag.
- `Back` → I.

**Ending (H)**
- Every end is a server request. Both buttons are inert while it runs. **The date is not ended until the server confirms.**
- Failure → the sheet stays on its step with `EndErrorBox` above the CTA; the CTA keeps its label and retries. Back still works.
- The first end to reach the server wins. If {name} ended it first, this request is refused and the app shows Date 08's screen for this user.
- On success: the date is **ended for both**. Nobody can tap I'm here, scan or confirm any more. The + 2 h close (Date 09) no longer applies. The Date screen's bars, Report card and Cancel my date are gone — the next screen is the review, Date 08, or Search.

## Data stored

- **On every end:** `end_reason` (met · partner_no_show · uncomfortable), who ended it, `entry`, timestamp, both people's I'm here and `met_confirmed` at that moment, and whether the end confirmed {name} (Yes, we met).
- **On Stay for now:** a discomfort flag + timestamp + user ID against the date. Internal only, never shown to either person.
- **On Head out now:** the pair is blocked from matching again (both directions, permanent).

## Build inventory

- **Client:** `DateStatusBar` `endFrom` wiring; `DateWrapSheet` (Did you meet? · `metConfirmed`); `ReportProblemSheet` (two options · `metConfirmed`); `WrapConfirm` (`secondary`, `error`); `NoShowGuide` (meet + 10 unlock); `NoShowConfirm`; `UncomfortableStep`; `EndErrorBox`; `ImHereFirstSheet` wired from Report (Date 03 builds it).
- **Server — the end endpoint validates, whatever the client sends:** date active · the ender has their own I'm here (or was confirmed) · `met` only from the meet time · `partner_no_show` only from meet + 10 and **never** when met for a fact · `uncomfortable` only with the ender's own I'm here. Then: ended state for both, confirming {name} on a Yes, the pair block on uncomfortable, the review route per person (flow 10), cancelling the + 2 h job, the discomfort flag store.
- **Remove:** everything under *Retire*.

## Acceptance criteria

- [ ] Before your own I'm here there is **no End date** anywhere; after it, End date is on the date status bar
- [ ] Before the meet time End date is **disabled** and reads `From {meet}` with the **agreed** time; it enables at the meet time while the screen is open
- [ ] Not met for a fact: End date opens **Did you meet {name}?** with Yes / No
- [ ] Met for a fact (scan or "{name} is here"): End date opens straight on **Thanks for showing up**; there is no Did you meet? question
- [ ] `Yes, we met` → C → `End date and review` ends the date as met and confirms {name} (check {name}'s record after a Yes when {name} never tapped I'm here)
- [ ] `No, we didn't meet` and Report → `My date isn't showing up` reach the same guide; the end is disabled before meet + 10 (`You can end the date from {meet + 10}`), enabled from it
- [ ] Thanks for waiting's `End date` ends the date with **no review**; Search opens again; your record shows the date as confirmed
- [ ] Report shows two options; once met for a fact, **only** `I don't feel comfortable`
- [ ] Either report option without your own I'm here shows Date 03's *Tap I'm here first*; `Not now` returns to the menu; nothing is ended
- [ ] `Head out now` ends the date; the two never see each other in Search again; **both records show the date as confirmed** (check {name}'s record when {name} never tapped I'm here)
- [ ] `Stay for now` stores a flag, closes the sheet and leaves the date active
- [ ] `NoShowGuide`, `NoShowConfirm`, `UncomfortableStep`, `EndErrorBox` and `WrapConfirm` exist **once each**
- [ ] Every end happens only after the server confirms; a failure shows H and the CTA retries; a second end from {name} at the same time does not end it twice
- [ ] The server refuses: an end without the ender's I'm here · `met` before the meet time · `partner_no_show` before meet + 10 or after met for a fact · `uncomfortable` without the ender's I'm here
- [ ] After any end, neither person can tap I'm here, scan or confirm; the + 2 h close does not run
- [ ] No pronoun in any string; *I'm in danger* and *Something else* are not reachable
- [ ] Until flow 10 ships, C / D's CTA reads `End date` and the review lines in C, D and L are hidden
- [ ] Copy matches the strings above exactly
- [ ] **Evidence of done:** screenshots of **A–J and L** at **375 × 667, 390 × 844 and 430 × 932** — 33 images (K is Date 03's). On 375 × 667, state that the CTAs on E, F and L are reachable. Plus two recordings on two phones: (1) both tapped I'm here by GPS → End date at the meet time → Yes → the other phone shows Date 08 "stating you both have met"; (2) only you tapped → No → wait to meet + 10 → End date → the other phone shows Date 08 not confirmed.

## Tracking

Taxonomy **1.4.39 → 1.4.40** · registry **1.4.45 → 1.4.46** (both in the attachment, `tracking/`). No new events; `event_count` stays 305.

| What | Event | Payload |
|---|---|---|
| End date sheet opens | `wrapup_opened` | **respecified** · `date_id`, `entry` (§45: `end_date_bar` only), `checked_in`, **`met_confirmed` NEW**, `minutes_vs_start` |
| Yes / No tapped | `wrapup_outcome_selected` | **respecified** · `date_id`, `outcome` (`met` · `partner_no_show`), `checked_in` — **never fires when met for a fact** |
| Report opens | `problem_report_opened` | `date_id`, `checked_in`, **`met_confirmed` NEW**, `minutes_vs_start` |
| Report option tapped | `problem_category_selected` | `date_id`, `category` (§44), `checked_in` — fires before *Tap I'm here first* |
| Tap I'm here first shown / used | Date 03's events | `arrival_entry` **`report`** (§41) |
| Date ended | `date_ended` | **respecified, server** · `date_id`, `end_reason` (§43), `entry` (§45), `ender_checked_in`, `partner_checked_in`, `checked_in_count`, **`met_confirmed` NEW**, `minutes_vs_start` |
| Stay for now | `problem_stay_flagged` | unchanged · server · `date_id`, `minutes_vs_start` |

There is no `screen_viewed` for A–L — they are sheets on `date_screen`.

**Value changes — read these:**
- §45 `end_entry` — **`checkin_bar_link` RETIRED** (removed). `end_date_bar` now means End date on the date status bar.
- `checked_in`, `ender_checked_in`, `partner_checked_in`, `checked_in_count` — **same names, new source:** I'm here (Date 03), not the old check-in. ⚠ A 17 Nov emitter compiles but reads the wrong state.
- §43 `date_end_reason` — values unchanged, meanings respecified (Yes / No, met for a fact, the end after Thanks for waiting). The other side's screen no longer follows `end_reason` alone.

**Rules for this story**
- `minutes_vs_start` counts from the latest agreed meet time; negative = before.
- `Cancel`, scrim, `Back`, `Message {name}`, a tap on a disabled button and `Not now` fire **nothing**.
- **`date_ended` fires once, on server success only.** A failed end fires nothing; a refused second end fires nothing.
- **Must not fire from this story:** `date_cancelled` (Date 07) · `calloff_*` (Date 11) · `safety_call_*` / `user_reported` (parked) · any flow 10 review event.
- **Never in a payload:** coordinates, distance, place, free text.

**Tracking acceptance criteria**
- [ ] `wrapup_opened` never carries `checkin_bar_link`; a tap on the disabled `From {meet}` button fires nothing
- [ ] With met for a fact: `wrapup_opened` (`met_confirmed true`) then `date_ended` — no `wrapup_outcome_selected`
- [ ] `date_ended` carries `met_confirmed` and the I'm here booleans on every end, and fires once per date
- [ ] `problem_category_selected` fires before *Tap I'm here first*; Date 03's events carry `arrival_entry report`

## Out of scope

The reviews (flow 10) · Date 08's screens · notifications (later pass) · *I'm in danger* and *Something else* (parked) · Instant Mode.

## Dependencies

- **Before:** Date 03 (I'm here state, `ImHereFirstSheet`, date status bar) · Date 01 update (footer switch).
- **After:** Date 08 reads the stored end · Date 09 skips an ended date · flow 10 opens the review route stored here.

# [Review 02] Late and no-show answers

**Parent:** [Epic] 10 Review your date (`review/tickets/00-epic.md`) · **Type:** Story · **Priority:** High
**Attachments:** `review-02-late-noshow-attachment.zip` (the handoff folder, `design_handoff_showup/`) · `review-02-late-noshow-spec-sheet.png`
**Blocks:** Review 03 (claimed variants: B's review reuses these follow-ups)
**Blocked by:** Review 01 (`ScreenRating`, its follow-up slots, `RatingSegment`, the complete rule, the review store)
**Release:** ships together with **Review 01 and 03**. It is a separate PR, not a separate release.

## Description

Review 01 built the review for two people who both turned up on time. This story fills in what opens under **Late** and **No** on the two attendance questions: how late, whether anyone reached out in Chat, and the **waiting branch**, the version of the review for someone whose date never arrived. It adds questions to `ScreenRating`. It builds no new component and changes no layout value.

**In this ticket: six frames, one screen.**

| Frame | Answers | What it shows |
|---|---|---|
| **A** {name} was late | Q2 = Late | How late were they? · Did {name} reach out to you via Chat? · the rest of the review unchanged |
| **B** {name} didn't show up | Q2 = No, Q1 ≠ No | The waiting branch instead of place → charms: how long you waited, the reach-out chain |
| **C** You were late | Q1 = Late | How late were you? · Did you reach out to {name} via Chat? · the rest unchanged |
| **D** You didn't show up | Q1 = No, Q2 = On time | Did you reach out to {name} via Chat? only. Place → charms removed, no waiting branch |
| **E** Neither of you showed up | Q1 = No, Q2 = No | D, plus *Did {name} reach out to you via Chat?* under Q2. Still no waiting branch |
| **F** You were late, {name} didn't show up | Q1 = Late, Q2 = No | Both: C's follow-ups under Q1, B's waiting branch under Q2 |

**Not in this ticket:** the claim headlines and *Tell us your side* (Review 03) · the canceller's locked review (Review 04) · A after I don't feel comfortable (Review 05).

## Decided before build (23 Nov 2026)

- **Both heads-up questions use "via Chat"**, and the partner one names `{name}`: `Did you reach out to {name} via Chat?` · `Did {name} reach out to you via Chat?`. The kit's *Did they send you a heads up?* is gone. The waiting branch's first question takes the same wording.
- **they / them are allowed.** Epic rule 6 bans *she / he / her / his* only. `How late were they?`, `How long did you wait for them?` and `Did they explain not showing up?` stay as drawn. **This supersedes the stricter reading in Review 01** ("`{name}` is repeated or the sentence is rewritten"). Review 01's strings do not change.
- **The bands have edges** (`enums.json` §49): `+5 min` = up to 5 · `+10` = 6–10 · `+15` = 11–15 · `>15` = more than 15 minutes. The UI labels stay as drawn. The reviewer picks a band; nothing is measured.
- **Nothing is pre-filled or locked from `end_reason`.** A who ended with *My date isn't showing up* answers *Did {name} show up?* freely. The server stores the answer beside `end_reason`; flow 11 compares them.
- **Every combination of answers is accepted.** `end_reason: met` with *Did you show up? = No* is stored as sent. No option is disabled, no warning shown. Contradictions are flow 11's.
- **Neither showed up still asks whether {name} reached out** (frame E, added 23 Nov 2026 after review). You weren't there to wait, so the waiting branch stays off, but whether {name} sent word is the evidence flow 11 needs from both sides.
- **What happens next** (Review 01's card) gets two cases here: *partner no-show* (the waiting branch) and *self no-show* (you answered No, frames D and E). The 18 Nov waiting-branch card stays deleted; this replaces it.
- Wherever this ticket says *place → charms* it means place, time, vibe and charms.
- **Answering No for yourself is not a verdict.** Whether the rate drops depends on the data: your Check-In, and whether you reached out in Chat. The card says so; it never says the rate *will* drop. (The canceller's case is Review 04, a different variant.)

## Layout: read this before building

⚠ **Extend Review 01's `ScreenRating`. Never fork it.** Every question here is a `RatingSegment`. If a value in this ticket seems to need a layout change to 01, stop and ask. The follow-up slots exist so it doesn't.

⚠ **Follow-ups open in place, under the card that asks for them.** A hidden follow-up is **removed from the column** and its answer **cleared**, not collapsed. That includes a whole waiting branch when Q2 changes away from No. Send review moves up and down with the content. One scroll container, no sticky footer (Review 01).

📎 All specs are on the attached **review-02-late-noshow-spec-sheet.png**: type, colour, sizing, spacing and layout rules, keyed ①–⑩. Black callouts are built here; **violet callouts are Review 01's**. The design system has colour and type tokens only, with no spacing scale, so the raw px values are intentional. Frames are drawn at full length with answers pre-filled. In the app nothing is pre-selected.

> **Reference implementation:** `design_handoff_showup/review/screen-rating-reference.jsx` (`ScreenRating`): the code that renders the attached spec sheet. Read values from it rather than measuring the PNG. Frames: A `initialOnTime="Late"` · B `initialOnTime="No"` · C `initialYouTime="Late"` · D `initialYouTime="No"` · E `initialYouTime="No" initialOnTime="No"` · F `initialYouTime="Late" initialOnTime="No"`. The `initial*` props exist for the sheet only. The branch logic is `showYouLate` · `selfNo` · `showYouHeadsUp` · `showSheLate` · `showSheHeadsUp` · `showNoShow` · `showRest` · `showReachedOut` · `showExplained` and the `complete` rule. The file also contains Review 03's hero payloads: **build only what this ticket lists**.
> Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css`
> **Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing.

## What is not ours

- **`ScreenRating`, `RatingSegment`, `dangerValue`, Send review and its loading / failure state.** Review 01. This ticket adds content to them.
- **The screen after Send review:** flow 11. Unchanged from Review 01.
- **The Show-up Rate decision.** This ticket stores answers. Nothing here changes anyone's rate, and no copy promises that it will (epic rule 3): the card says *can drop*, always after *if our data matches* or *depending on*.
- **The *What happens next* card itself:** Review 01. This ticket adds two cases.

## Copy: final strings

`{name}` = the match's first name. Never *she / he / her / his*; *they / them* where written below.

**Under Did {name} show up? = Late**
- `How late were they?`: `+5 min` · `+10` · `+15` · `>15`
- `Did {name} reach out to you via Chat?`: `Yes` · `No`

**Under Did you show up to {name}? = Late**
- `How late were you?`: `+5 min` · `+10` · `+15` · `>15`
- `Did you reach out to {name} via Chat?`: `Yes` · `No`

**Under Did you show up to {name}? = No**
- `Did you reach out to {name} via Chat?`: `Yes` · `No`

**Under Did {name} show up? = No, when Did you show up? = No**
- `Did {name} reach out to you via Chat?`: `Yes` · `No`

**Waiting branch (Did {name} show up? = No, and Did you show up? ≠ No)**
- `How long did you wait for them?`: `+5 min` · `+10` · `+15` · `>15`
- `Did {name} reach out to you via Chat?`: `Yes` · `No`
  - Yes → `Did they explain not showing up?`: `Yes` · `No`
    - Yes → `Was the explanation reasonable?`: `Yes` · `No`

**What happens next, the cases this ticket adds** (Review 01's card; it still ends with `Send your review. Then check your Show-up Rate, and Search reopens.`)
- *partner no-show* (Q2 = No, Q1 ≠ No): `We're sorry to hear {name} didn't show up.` · `We will review your feedback. If our data matches your review, {name}'s Show-up Rate can drop.`
- *self no-show* (Q1 = No, whatever Q2 is): `We will review your feedback.` · `Depending on the data from your date — your Check-In, and whether you reached out in Chat to let {name} know and give them the chance to use their time differently — your Show-up Rate can drop.` · `You and {name} will not match again.`

Product terms capitalise exactly: **Show Up · Show-up Rate**.

## Behaviour

**Which follow-ups show.** Q1 = *Did you show up to {name}?* · Q2 = *Did {name} show up?*

| Q1 | Q2 | Under Q1 | Under Q2 | Place, time, vibe, charms |
|---|---|---|---|---|
| On time | On time | — | — | shown (Review 01) |
| On time | Late | — | How late were they? · reach-out | shown |
| On time | No | — | waiting branch | **removed** |
| Late | On time | How late were you? · reach-out | — | shown |
| Late | Late | How late were you? · reach-out | How late were they? · reach-out | shown |
| Late | No | How late were you? · reach-out | waiting branch | **removed** |
| No | On time | Did you reach out to {name} via Chat? | — | **removed** |
| No | Late | Did you reach out to {name} via Chat? | How late were they? · reach-out | **removed** |
| No | No | Did you reach out to {name} via Chat? | Did {name} reach out to you via Chat? (**no waiting branch**) | **removed** |

- Q1 = No removes place → charms and the waiting branch. Q2 itself stays and is required, and its Late / No follow-ups stay as in the table.
- **The reach-out chain is gated.** *Did they explain not showing up?* shows only after *Did {name} reach out to you via Chat?* = Yes; *Was the explanation reasonable?* only after *Did they explain* = Yes. A No ends the chain: every question below it is removed and cleared.
- **Changing an answer** removes every follow-up it no longer asks for and **clears their answers** (Review 01's rule, now with real follow-ups). Switching Q2 from No to On time brings back place → charms **empty**. Switching Q1 to No and back does the same.
- The waiting branch ends on its last shown question. Then Review 01's *What happens next*, then Send review.
- **Which case the card shows:** Q1 = No → *self no-show* (wins over everything) · else Q2 = No → *partner no-show* · else Review 01's vibe cases. It switches the moment an attendance answer changes.
- Only the two attendance questions turn red on No (`dangerValue`, Review 01). Every follow-up uses the default selection.

**Send review**

- Enabled when **every shown question** is answered, follow-ups included (Review 01's `complete` rule, extended). Charms still never block it.
- The request carries the **shown** answers only. A removed follow-up is not sent, not even as `false`.
- No change to loading, failure, idempotency or routing (Review 01).

**Server**

- Stores the branch answers on the review record next to `end_reason`. No validation against `end_reason`; any combination is valid.
- **No Show-up Rate change happens here.** Flow 11 reads these answers with the 07a evidence (check-ins, whether a message or Action chip was sent before the date).

**Edge cases**

- **Q1 = No and Q2 = No:** frame E. One follow-up under each; no waiting branch.
- **Q2 = No, then Q1 changed to No:** the waiting branch is removed and its answers cleared.
- **A after My date isn't showing up who answers Q2 = On time:** stored as answered, `end_reason: partner_no_show` alongside. No warning.

## Data stored

- **Per review, only when shown:** how late (self, partner) as §49 bands · each heads-up / reach-out answer · how long you waited (§49) · did they explain · was the explanation reasonable.
- No free text in this ticket. The time typed and the place name stay Review 01's.

## Build inventory

- **Client:** the follow-ups under Q1 and Q2 · the waiting branch with the gated reach-out chain · the two *What happens next* cases · the clear-on-change rule for every follow-up · the extended `complete` rule · sending only shown answers.
- **Server:** the branch fields on the review record and in `rating_submitted`, each present only when its question was shown.
- **Not built here:** Review 03's hero payloads and *Tell us your side* · Reviews 04 and 05 · flow 11.

## Changes to other tickets

- **Review 01:** *Decided before build* bullet *No pronouns* is narrowed: **they / them are allowed**, *she / he / her / his* never (23 Nov 2026). No Review 01 string changes.
- **Epic** rule 6 and `review/README.md` rule 6 are updated to match.

## Acceptance criteria

- [ ] Each row of the *Which follow-ups show* table renders exactly the listed questions, on all three devices
- [ ] Q1 = No removes place, time, vibe and charms **and** shows no waiting branch, whatever Q2 is
- [ ] Q1 = No with Q2 = No asks *Did {name} reach out to you via Chat?* under Q2 (frame E)
- [ ] Q2 = No with Q1 ≠ No replaces place → charms with the waiting branch, which ends on its last question
- [ ] *Did they explain not showing up?* shows only after reach-out = Yes; *Was the explanation reasonable?* only after explained = Yes; a No removes and clears everything below it
- [ ] Changing any answer removes the follow-ups it no longer asks for and clears them; returning shows them empty
- [ ] Send review is enabled only when every shown question is answered, follow-ups included
- [ ] The request and `rating_submitted` contain only the answers to questions that were shown
- [ ] Nothing is pre-selected or locked from `end_reason`; every combination is accepted and stored
- [ ] *What happens next* shows *partner no-show* on B and F, *self no-show* on D and E, and Review 01's vibe cases on A and C; switching Q1 to No switches it to *self no-show* at once
- [ ] No *she / he / her / his* anywhere; `{name}` comes from the closed date
- [ ] `ScreenRating` is extended, not copied: one component file, no layout value changed from Review 01
- [ ] Copy matches the strings above exactly
- [ ] **Evidence of done:** screenshots of frames **A–F at 375 × 667, 390 × 844 and 430 × 932** (top and bottom of the scroll each); on 375 × 667 confirm Send review is reached by scrolling and nothing is clipped. Plus one recording: answer Q2 = No → walk the reach-out chain Yes → Yes → switch reach-out to No (chain collapses) → switch Q2 to On time (place → charms return, empty) → switch Q1 to No (everything below collapses) → send.

## Tracking

Event names come from `design_handoff_showup/tracking/events.json`. Use them exactly: do not invent names, and do not restate a payload the registry already defines. **Registry 1.4.42 / taxonomy 1.4.36.** No event is added, renamed or removed by this ticket.

| What | Event | Payload |
|---|---|---|
| Review stored (server) | `rating_submitted`, already respecified by Review 01 | This ticket fills the branch fields: `self_late_by` · `partner_late_by` · `waited_for` (§49) · `self_heads_up` · `partner_heads_up` · `partner_reached_out` · `partner_explained` · `explanation_ok`. Each **only when its question was shown**, per the field notes in `events.json` |

**Rules for this screen**

- `screen_viewed` and `review_variant_shown` are Review 01's and do not change: one per mount, `variant: normal`.
- **Absent, not false.** A field whose question was not shown is left out. `self_heads_up: false` means *No*, never *not asked*.
- ⚠ **Two fields, one label.** `partner_heads_up` (under Q2 = Late, or Q2 = No when Q1 = No) and `partner_reached_out` (waiting branch) are both asked as *Did {name} reach out to you via Chat?*. Map by **branch**, not by label. They are never both present on one review.
- ⚠ **§49 now has edges (registry 1.4.42):** `5` = up to 5 · `10` = 6–10 · `15` = 11–15 · `over_15` = more than 15. Values unchanged; an emitter mapping `+5 min` to anything but `5` is wrong.
- **Must NOT fire:** any event for *What happens next*, opening a follow-up, a single answer tap, or the reach-out chain collapsing · `review_field_locked_shown` (Review 04) · `rating_skipped` / `rating_dismissed` (retired).
- **Never in a payload:** the match's ID, free text.

**Tracking acceptance criteria**

- [ ] On a frame B review, `rating_submitted` carries `partner_attendance: no`, `waited_for`, `partner_reached_out` and, only if asked, `partner_explained` / `explanation_ok`; it carries no `met_at_*`, `vibe` or `charm_*`
- [ ] On a frame D review, `rating_submitted` carries `self_attendance: no` and `self_heads_up`, and no waiting-branch field
- [ ] On a frame E review, it carries `self_heads_up` and `partner_heads_up`, and no `waited_for` or `partner_reached_out`
- [ ] `partner_heads_up` and `partner_reached_out` never appear on the same review
- [ ] No event fires for a follow-up opening or an answer tap

**Currently in the build: none of it.** Every row above is `Not built`.

## Out of scope

The claim headlines and *Tell us your side* (Review 03). The canceller's review (Review 04). A's review after I don't feel comfortable (Review 05). What the answers do to the Show-up Rate (flow 11). Push and review reminders (notifications pass).

## Dependencies

- **Review 01:** `ScreenRating`, the follow-up slots, `RatingSegment` incl. `dangerValue`, the `complete` rule, the review store
- **Flow 11:** reads every field this ticket stores. **Hold the release of Reviews 01–03 until flow 11's screen exists** (Review 01)
- **Tracking registry 1.4.42 / taxonomy 1.4.36**

## Open before the sprint

1. **How flow 11 weighs these answers.** The 20 Nov 2026 rule names the four conditions for a no-show penalty; how *late*, the bands and *Was the explanation reasonable?* count is decided in flow 11. This ticket only stores them.
2. **Show-up Rate display format:** see the epic. *What happens next* names the rate but never a value or an amount.

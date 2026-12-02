# [Review 01] Rate the date: the review and the send

**Parent:** [Epic] 10 Review your date (`review/tickets/00-epic.md`) · **Type:** Story · **Priority:** High
**Attachments:** `review-01-rate-the-date-attachment.zip` (the handoff folder, `design_handoff_showup/`) · `review-01-rate-the-date-spec-sheet.png`
**Blocks:** Review 02 (Late / No branches) · Review 03 (claimed variants) · Review 04 · Review 05 — all extend this screen
**Blocked by:** Date 06 (the *ended, review pending* state, `end_reason`) · Search 03 (`TabBar` disabled state). See *Dependencies*
**Release:** ships together with **Review 02 and 03**. They are split so each is one reviewable PR, not three releases.

## Description

After a date ends, each person sends a short review: did you show up, did they, where and when you met, and how it went, plus optional charms. This story builds the screen and everything under it: the shell, the question card, the send, the failure state, the review store and the Search block. Reviews 02–05 add branches and variants to **this** component.

**In this ticket — two frames:**

| Frame | What it shows |
|---|---|
| **A** The review | The normal review when both answer **On time**: hero, Why we ask, the two attendance questions, place, time, vibe, charms, *What happens next*, Send review |
| **B** Send failed | The same screen after a failed send: answers kept, error above the button |

**Not in this ticket:** what opens under **Late** and **No** (Review 02) · the claim headlines and *Tell us your side* (Review 03) · the canceller (Review 04) · A after I don't feel comfortable (Review 05).

## Decided before build (17–18 Nov 2026)

- **No back, no close, no skip.** Settings is the only other place the user can go. The kit's old close button and skip are gone; `rating_dismissed` and `rating_skipped` are retired.
- **No deadline. A person who never sends the review never searches again.** Every app open returns here until it is sent.
- **No pronouns.** `{name}` is repeated or the sentence is rewritten (*I'd love to see {name} again*).
  ⚠ *Narrowed 23 Nov 2026 by Review 02:* *they / them* are allowed; only *she / he / her / his* are banned. No string in this ticket changes.
- **No Premium make-good** anywhere in the review. Premium is never given away.
- **Charms stay in MVP.** The receiver's profile shows them (Search 01 *Charms from past dates*) as a **count per charm, never the giver's name**.
- **Send failed reuses Date 06's `EndErrorBox`** with review copy. One error box in the app, not two.
- **Send review → the Show-up Rate screen (flow 11)**, for every variant.
- **What happens next** (23 Nov 2026): one card directly above Send review whose content follows the variant and the answers given. This ticket builds the card (`WhatHappensNext` + `whatHappensCase`) and three cases: *see again*, *no rematch* and *pending*. Reviews 02–04 add their cases to **this** card; nobody builds a second one.

## Layout — read this before building

⚠ **One component for every review.** Build `ScreenRating` so a question can open follow-ups underneath it and the hero can take a payload. Review 02 fills the follow-up slots under the two attendance questions; Review 03 adds hero payloads; 04 and 05 reuse the shell. Never fork.

⚠ **One scroll container, no sticky footer.** Hero → Why we ask → questions → charms → *What happens next* → error (B) → Send review → hint → spacer above the TabBar. Follow-ups open **in place**. A hidden block is removed from the column, not collapsed. On every device Send review is reached by scrolling.

📎 All specs are on the attached **review-01-rate-the-date-spec-sheet.png**: type, colour, sizing, spacing and layout rules, keyed ①–⑮. Black callouts are built here; **violet callouts are another ticket's UI**; **red** is the failure state. The design system has colour and type tokens only, with no spacing scale, so the raw px values are intentional. Frame A is drawn at full length with *Why we ask* open and answers pre-filled; in the app nothing is pre-selected and *Why we ask* is collapsed.

> **Reference implementation:** `design_handoff_showup/review/screen-rating-reference.jsx` (`ScreenRating`, `RatingSegment`) — the code that renders the attached spec sheet. Read values from it rather than measuring the PNG. Frames: A `initialOnTime="On time"` · B `initialOnTime="On time" sendError`. The `initial*` props exist for the sheet only. The file also contains Review 02 and 03's branches — **build only what this ticket lists**.
> Shell components: `design_handoff_showup/components/shared.jsx` · `EndErrorBox`: `design_handoff_showup/date/screen-wrap-report-reference.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css`
> **Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing.

## What is not ours

- **`TabBar`** and its disabled state — Search 03. This ticket passes `disabled` and the hint.
- **`EndErrorBox`** — Date 06. This ticket passes `text`.
- **The screen after Send review** — flow 11 (Show-up Rate). This ticket routes into it.
- **The screens before** — Date 06 / 08 / 09. This ticket is their *Proceed to review* target.
- **The time picker** is the OS's. Request a time input; style none of it.
- **Status bar and home indicator** are mocks. Anchor to the safe-area insets.

## Copy — final strings

`{name}` = the match's first name. `{place}` = the latest agreed place name. `{time}` = the latest agreed meet time, HH:mm, in the device's 12 h / 24 h setting. Never a pronoun.

- Header: `Review your date`
- Hero: `You're amazing for *showing up*.` · `Every real-life meeting is a step toward finding what you're looking for. **Thank you for being real.**`
- Why we ask (collapsed): `We use your feedback to make sure only reliable and honest people remain in our app. Your feedback can impact the Show-up Rate of your date — please provide honest answers. Your responses stay private.` ¶ `**How your Show-up Rate changes.** When you both confirm you attended, your Show-up Rate goes up. If your answers don't match, we check your Check-In at the meeting place and whether you reached out to {name} in Chat before the date. We never read your messages. It can go down if you didn't attend, didn't reach out and didn't explain what happened. Reaching out gives {name} the chance to use the time differently — it's simply a matter of respect.` ¶ `We also use your answers to fine-tune our meeting time and location suggestions — so every future date starts somewhere that just works. It's all part of keeping the experience effortless and making dating as simple as possible.`
- `Did you show up to {name}?` — `On time` · `Late` · `No`
- `Did {name} show up?` — `On time` · `Late` · `No`
- `Did you meet at {place}?` — `Yes` · `No` → No: `Where did you meet?` · placeholder `Enter location name`
- `Did you meet at {time}?` — `Yes` · `No` → No: `When did you meet?` · time picker
- `How was your time with {name}?`
  - `I'd love to see {name} again` · `Positive impact: You can match again in the future.`
  - `A nice meeting, but no spark` · `Positive impact · no rematch with this person`
  - `Not quite my vibe` · `No impact · no rematch`
- Charms: `Send {name} a charm?` · `{name} can add them to their profile. Pick as many as fit.` · labels per `enums.json` §51, in this order: Spark · Butterflies · Green flag · Made me laugh · Great listener · Good vibes · Felt safe · Curious mind · Easy to talk to · Made me feel seen · Felt a connection · Genuinely kind · Great energy · Easygoing · Felt romantic · Confident
- *What happens next* card. Label: `What happens next`. Always ends with `Send your review. Then check your Show-up Rate, and Search reopens.` (700). Above it, per case:
  - *see again* (both attended, vibe = I'd love to see {name} again): `We're happy to hear you had a great time. Tell your friends about Show Up.` · `You and {name} can match again if {name} would also love to see you again.`
  - *no rematch* (both attended, vibe = no spark or not my vibe): `You and {name} will not match again.`
  - *pending* (an attendance or the vibe question not answered yet): the closing line only
- `Send review` · while disabled: `Answer every question above to send your review.`
- Send failed: `Couldn't send your review. Check your connection and try again.`
- TabBar hint: `Search reopens after your review and your Show-up Rate.`

Product terms capitalise exactly: **Show Up · Show-up Rate**.

## Behaviour

**Entry**

- Reached from Date 08 / 09's `Proceed to review` and directly from Date 06's ends. The **server** returns the variant (§47) with the date; the client never infers it. This ticket handles `normal`; Review 03 adds the claimed ones.
- Opens with **nothing selected**, *Why we ask* collapsed, Send review disabled.
- No back, no close, no swipe; Android back does nothing. TabBar: Search, Likes, Instant disabled with the hint; Settings opens.

**Answers**

- One answer per question; tapping another changes it. Changing an answer **removes** the follow-ups it no longer asks for and **clears their answers**.
- Place = No → *Where did you meet?* is required (non-blank). Time = No → *When did you meet?* is required.
- Charms show only after vibe row 1 or 2. Any number, 0 allowed, tap toggles. Switching vibe to row 3 hides them and clears the picks.
- A selected **No** on either attendance question turns red (`dangerValue`). Its follow-ups are Review 02; here the slot under each card stays empty.
- **Send review is enabled when every shown question is answered**, follow-ups included. Charms never block it.
- **What happens next** updates as answers change, with no animation and no tap. It never says whether {name} chose *see again*: the rematch line is conditional on both.

**Send**

- Send review → one request with the shown answers only (hidden answers are not sent) and the free text. Loading state; a second tap does nothing.
- Server stores **one review per person per date**; a second send for the same person and date is rejected and the client treats it as sent. Sets the person's state to *review sent*. Fires `rating_submitted`.
- Success → the **Show-up Rate screen (flow 11)**.
- The Chat check behind *Why we ask* is **yes/no only**: whether a message or Action chip was sent to {name} before the date. Message content is never read, stored with the review or used for the Show-up Rate.
- **Failure (frame B):** every answer stays, the button re-enables, and `EndErrorBox` with the send-failed text sits directly above it. The box goes on the next tap of Send review. Nothing is stored.

**The Search block (server)**

- From *ended, review pending* (Date 06) until *review sent*, Search, Likes and Instant are blocked for that person. **No timeout, no deadline.**
- Each person is unblocked by **their own** send; the other person's review does not matter.
- Every app open while *review pending* goes to the Date 08 / 09 screen if the review was never opened, else straight to the review.

**Edge cases**

- **App killed mid-review:** nothing is stored until Send review; the review reopens empty.
- **The other person deletes their account before you send:** you still send; the review is stored against the date.

## Data stored

- **Per person per date:** variant, `end_reason`, each shown answer, charm ids, timestamps, user ID, date ID.
- **Free text, kept apart:** *Where did you meet?*, *When did you meet?*. Internal only; read only when the two reviews contradict each other or a person reaches the suspension threshold. **Never in analytics, never shown to the other person.**
- **Charms** are counted on the receiver. The giver is stored for abuse handling only and never shown.
- **The person's state:** *review sent*.

## Build inventory

- **Client:** `ScreenRating` with a follow-up slot under each question and a hero payload; `WhatHappensNext` + `whatHappensCase` (cases added by later tickets); `RatingSegment` incl. `dangerValue`, `locked` and `lockedHint` (Review 04 uses `locked`); the vibe card; the charm grid; the place and time follow-ups; the complete rule; the send with loading and failure; routing to flow 11; the no-exit rule; the disabled set for `TabBar`.
- **Server:** the review endpoint (one per person per date, idempotent); the review store with free text kept apart; *review pending → review sent*; the Search / Likes / Instant block with no timeout; the variant per person from `end_reason` and role; charm counts on the receiver; `rating_submitted`.
- **Not built here:** the Late / No branches (02) · the claimed variants (03) · Reviews 04 and 05 · flow 11 · push and reminders.

## Changes to other tickets

- **Search 01:** *Charms from past dates* now has a source. Sample data in `screen-search-profile-reference.jsx` and `screen-search-grid-reference.jsx` is replaced with §51 ids and labels plus a count (`Spark ×4`) — **never a giver's name**.
- **Date 08 / Date 09:** `Proceed to review` targets this screen. `you-no-showed` and `date-ended-discomfort` land on Review 03's variants of it.

## Acceptance criteria

- [ ] The review opens with nothing selected, *Why we ask* collapsed and Send review disabled with its hint
- [ ] There is no back, close or swipe-down; Android back does nothing; Settings opens from the TabBar; Search, Likes and Instant show the hint
- [ ] Place = No and Time = No open their follow-up, which is required; a blank place keeps Send review disabled
- [ ] Charms appear only after vibe row 1 or 2; switching to row 3 hides and clears them
- [ ] Send review is enabled only when every shown question is answered; charms never block it
- [ ] A send stores one review per person per date; a retry or double tap never stores two
- [ ] A failed send keeps every answer, shows `EndErrorBox` with the send-failed text above the button, and the button retries
- [ ] After a successful send the person lands on the flow 11 Show-up Rate screen
- [ ] A person who has not sent their review cannot use Search, Likes or Instant after any number of restarts, with no timeout; sending unblocks only that person
- [ ] No pronoun appears; `{name}`, `{place}` and `{time}` come from the closed date's latest agreed values
- [ ] No free text reaches analytics or the other person
- [ ] `ScreenRating` has a follow-up slot under each question and a hero payload prop, so 02 and 03 add content without changing a layout value
- [ ] *What happens next* sits directly above Send review, shows *pending* until both attendance questions and the vibe are answered, then *see again* or *no rematch*; changing the vibe changes the card
- [ ] Copy matches the strings above exactly
- [ ] **Evidence of done:** screenshots of frames **A and B at 375 × 667, 390 × 844 and 430 × 932** (top and bottom of the scroll each); on 375 × 667 confirm Send review is reached by scrolling and nothing is clipped. Plus one recording: End date → We met → review → airplane mode → Send review fails → answers still there → airplane mode off → send → Show-up Rate; kill and reopen before sending → back in the review, Search still blocked.

## Tracking

Event names come from `design_handoff_showup/tracking/events.json`. Use them exactly — do not invent names, and do not restate a payload the registry already defines. **Registry 1.4.41 / taxonomy 1.4.36.**

| What | Event | Payload |
|---|---|---|
| Review shown | `screen_viewed` | `screen_id: "review_rate_date"`, `screen_name: "Review - Rate the date"` (§11 — **NEW row**), `referrer_screen_id` |
| Which review | `review_variant_shown` — **RESPECIFIED** | `date_id` (**NEW**), `variant` (§47 — **NEW value set**), `end_reason` (§43 — **NEW**) |
| Review stored (server) | `rating_submitted` — **RESPECIFIED** | This ticket sends `variant`, `end_reason`, `self_attendance` / `partner_attendance` (§48), `met_at_place`, `met_at_time`, `vibe` (§50), `would_meet_again`, `charm_ids` (§51), `charm_count` — **all NEW**. The branch fields (`*_late_by`, `*_heads_up`, waiting branch) are Review 02's; `has_your_side` is Review 03's. `stars` · `showed_up` · `tags` · `has_free_text` **REMOVED** |

**Rules for this screen**

- `screen_viewed` and `review_variant_shown` fire on every mount, including a reopen before sending. `referrer_screen_id` is the Date 06 / 08 / 09 screen; absent on a cold start.
- `rating_submitted` fires **once per person per date**, from the server, on a stored review only. A field that was not asked is **absent**, not `false` or `null`. A failed send fires nothing.
- `would_meet_again` = `vibe == see_again`. Keep it: the matching rematch rule reads it.
- **Value renamed:** `variant` no longer carries `both_met`, `partner_late` or `partner_no_show`. Those are answers now (`partner_attendance`). A half-written emitter still compiles — check it.
- **Must NOT fire:** `rating_skipped` and `rating_dismissed` (**RETIRED**) · `rating_prompted` (notifications pass) · `review_field_locked_shown` (Review 04) · any event for *Why we ask*, *What happens next*, a single answer tap, a charm tap or the send failure.
- **Never in a payload:** the place name, the time typed, the match's ID.

**Tracking acceptance criteria**

- [ ] `screen_viewed` with `screen_id: review_rate_date` and `review_variant_shown` with `variant: normal` fire on every mount
- [ ] `rating_submitted` fires once per stored review, with only the fields of the questions shown
- [ ] No free text appears in any event
- [ ] `rating_skipped` and `rating_dismissed` are not emitted anywhere

**Currently in the build: none of it.** Every row above is `Not built`.

## Out of scope

The Late / No follow-ups and the waiting branch (Review 02). The claim headlines and *Tell us your side* (Review 03). The canceller's review (Review 04). A's review after I don't feel comfortable (Review 05). The Show-up Rate screen and the automated check (flow 11). Push and review reminders (notifications pass).

## Dependencies

- **Date 06:** *ended, review pending*, `end_reason`, `EndErrorBox` · **Date 08 / 09:** the screens whose *Proceed to review* lands here
- **Search 03:** `TabBar` disabled state · **Search 01:** *Charms from past dates*, consuming §51
- **Flow 11:** the Show-up Rate screen after Send review. **Hold the release of Reviews 01–03 until flow 11's screen exists**
- **Shared:** `Phone`, `AppHeader`, `Card`, `Button`, `Icon`
- **Tracking registry 1.4.41 / taxonomy 1.4.34**

## Open before the sprint

1. **The screen after Send review** — defined in flow 11.
2. **Push and review reminders** — defined later (notifications pass). A user who never sends stays blocked.
3. **Show-up Rate display format** — final design in flow 11 and on the profile. This screen names the rate in *Why we ask* only and **never shows a value or an amount** (confirmed 19 Nov 2026; amounts set in flow 11, 20 Nov 2026).

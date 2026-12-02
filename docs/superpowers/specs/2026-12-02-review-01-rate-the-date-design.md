# Review 01 — Rate the date: the review and the send — design

SHOWUP-203 (Jira, In Progress, Esma), requested 2 Dec 2026. Parent epic 10 (SHOWUP-207). Jira has **no comments**.

## 1. Sources and authority

- **Behaviour, scope and copy:** the Jira description, synced verbatim to `design_handoff_showup/review/tickets/01-rate-the-date.md` from `Show Up Design System (7).zip`. If the two ever differ, **Jira wins**.
- **Numbers:** `design_handoff_showup/review/screen-rating-reference.jsx` (`RatingSegment`, `WhatHappensNext`, `whatHappensCase`, `ScreenRating`). Build ONLY what ticket 01 lists: the file also holds Review 02/03 branches.
- **Sheet:** `review-01-rate-the-date-spec-sheet.png/.html` (callouts 1 to 15). It wins on nothing.
- **Tracking:** registry 1.4.42 / taxonomy 1.4.36 (the zip's; the ticket text says 1.4.41 / 1.4.36, take the zip's files).
- Order of authority: reference on numbers, ticket on behaviour, scope and copy, PNG on nothing.

## 2. Esma's decisions (2 Dec 2026)

- **D1. Send review lands on Search through ONE marked slot**, the same way Date 08's `Proceed to review` does today (`landAfterEnd` then `findNextDate`). Flow 11 (Show-up Rate) does not exist. Wiring it later is a one-line change at that slot.
- **D2. The Search block is BUILT and SWITCHED OFF** (`REVIEW_BLOCK_ENABLED`, unset or anything but `true` is off), like `DATE_TIMEOUT_ENABLED`. Fully tested with the switch on and off.

## 3. Controller rulings

- **R1. The old review code stays.** `POST /dates/:id/confirm`, `dateLocksUser` and `reviewWindowError` apply only to a still-`confirmed` date and never meet an ended one. Not removed, not edited. The new block is a separate guard.
- **R2. The review is a new table**, `date_reviews`, one row per person per date (unique `(date_id, user_id)`). Free text is kept in a separate table or column group the analytics layer cannot read. The old `a_rating` / `a_confirmed_happened` are not reused.
- **R3. Animations come from the reference, nothing more.**
  - Follow-up slots: `su-mismatch-in` 220 ms (240 for the whole no-show branch, which is Review 02), brand curve `cubic-bezier(.22,1,.36,1)`. Review 01 opens NO follow-up except Place = No and Time = No.
  - *Why we ask* chevron rotates 180 deg over 200 ms (brand curve); its body appears with `su-mismatch-in` 200 ms.
  - Segment fill, colour and shadow follow state in 160 ms; vibe tile border 180 ms; charm tile 160 ms (border, background).
  - *What happens next* updates with NO animation (ticket).
  - The button keeps the kit's 0.98 press. Reduced motion: every one of these is instant.
- **R4. Pronouns.** Only `{name}`, `{place}`, `{time}` (ticket narrowed 23 Nov: *they / them* are allowed, *she / he / her / his* are not). A checker pins this.
- **R5. The variant comes from the server** (`review_variant`, enums §47). The client never infers it. This ticket handles `normal`; an unknown value must NOT crash a read (parse leniently, show nothing review-like and keep the date flow as it is). That is the M-4 trap from Date 08.
- **R6. Eyebrow tracking.** React numeric `letterSpacing` is px (0.12 px for the segment eyebrow, 0.08 px elsewhere), never em.

## 4. Scope

**Built:**
- *Client (both apps):* `ScreenRating` with a follow-up slot under each question and a hero payload prop; `RatingSegment` incl. `dangerValue`, `locked`, `lockedHint`; the vibe card; the charm grid (16 charms, §51 order and labels); the Place and Time follow-ups; `complete()`; `WhatHappensNext` + `whatHappensCase` with `see_again`, `no_rematch`, `pending`; Send review with loading and the failure state (`EndErrorBox` reused); the no-exit rule (no back, close or swipe, Android back does nothing); the `TabBar` disabled set (Search, Likes, Instant) with the hint; the routing; `screen_viewed`, `review_variant_shown`.
- *Server:* the review endpoint (one per person per date, idempotent, retried send treated as sent); the store; *review pending to review sent*; the Search / Likes / Instant block (switch off by default); the variant per person from `end_reason` and role; charm counts on the receiver; `rating_submitted` (server, once, stored reviews only).
- *Dev frames and evidence:* frames A and B; fit; screenshots; the pixel audit; the checker.

**Not built:** Late / No follow-ups (02), the claimed variants (03), 04, 05, flow 11, push and reminders. Search 01's *Charms from past dates* sample data is updated to §51 ids, labels and counts (the ticket's "Changes to other tickets"): sample data only, never a giver's name.

## 5. Server rulings

- **Variant mapping (this ticket: `normal` only):** `met`, `timed_out` and the ender of `partner_no_show` get `normal`; everything else returns the variant the ticket epic table names, but the client only renders `normal`. The server returns the variant **with the ended outcome of `GET /me/date`** (and the active date read), per person.
- **Endpoint:** `POST /dates/:id/review`, tag `dates`, operationId `submitReview`. Authenticated. Body = the shown answers only (hidden answers are not accepted). Runs inside the per-date pessimistic lock used by Date 06 (`date-end.service.ts` pattern). A second send for the same person and date returns success without storing (idempotent). Validation: required questions per the `normal` branch; place text non-blank when `met_at_place = no`; time present when `met_at_time = no`; charm ids must be §51 ids, deduplicated.
- **The block:** while the switch is on, a person with an ended or timed-out date (variant requires a review) whose own review is not sent is refused by Search, Likes and Instant. No timeout. Each person is unblocked by their own send. Refusal convention: 409 with `code: 'review_pending'` (the `refusalException` shape), NOT the old plain 400. With the switch off, nothing changes.
- **Free text** (`where`, `when`): stored apart, internal only, never in analytics, never returned to anyone. The analytics privacy list gets the keys.
- **Charm counts** on the receiver: a count per charm per receiver, the giver stored for abuse handling only and never returned.
- **`rating_submitted`:** emitted from the server once per stored review, with only the fields of the questions shown (absent, not false or null). `would_meet_again = (vibe == see_again)`. Never the place, the time typed or the match's id.
- **Late and No are stored as given.** The follow-up fields arrive with Review 02, which extends `checkNormalReview`. A row stored before then lacks them by design, and no amend path exists: the release holds 01 to 03 together. A JSON null is never an answer: it counts as missing where required and is refused where not asked.
- **Retired:** `rating_skipped`, `rating_dismissed` fire nowhere; `rating_prompted`, `review_field_locked_shown` are not fired here.

## 6. Client rulings

- **Entry.** Date 06's ends and Date 08 / 09's `Proceed to review` open `ScreenRating` (replacing today's `landAfterEnd` / `startReview` placeholder). The end stays unseen until Send review succeeds, so every read and launch returns to the review (D1: then Search through the slot).
- **While the Search block switch is off** the review screen is still shown after an end (the screen is the product), but nothing server-side blocks Search. Both facts are tested.
- **State.** One owner per screen (`ReviewModel` / `ReviewViewModel`): answers, the send state, the retry. Answers are NOT persisted across a kill (ticket: reopens empty). Process death on Android: the screen reopens empty.
- **Send.** One request with the shown answers; loading state; a second tap does nothing; failure keeps every answer, re-enables the button and shows `EndErrorBox` directly above it; the box goes on the next tap. Offline is a failure.
- **`complete()`** exactly as the reference, limited to this ticket's branches.
- **Time input.** The OS time picker; style none of it; value stored as HH:mm.
- **Scroll.** One scroll container, no sticky footer; follow-ups open in place; a hidden block is removed from the column, not collapsed; Send review is reached by scrolling at 375 x 667.
- **44 pt floor everywhere** (segments are 44, charm tiles min 88, the vibe tiles are tall enough).

## 7. Review focus

1. `complete()` and `whatHappensCase` equal the reference for every combination this ticket reaches (a table test).
2. Changing an answer removes the follow-ups it no longer asks for and clears their answers; vibe row 3 clears the charms.
3. No second review is ever stored (idempotency, double tap, retry after a lost response).
4. The block: off by default; on, a person is unblocked only by their own send; the other person's review does not matter.
5. No free text in any analytics payload; no pronoun anywhere; copy equals Jira.
6. Pixel fidelity against the reference rendered in Chrome, at 375, 390, 430 and 320 widths; frame A and frame B.
7. Both apps stay in parity; iOS compiled in CI.

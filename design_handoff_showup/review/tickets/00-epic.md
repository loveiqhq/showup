# [Epic] 10 Review your date

**Type:** Epic · **Priority:** High
**Handoff folder:** `design_handoff_showup/review/` — read `README.md` first
**Design source:** Show Up UI kit, section `10 · Review your Date` (`ui_kits/show-up/screens-date.jsx`; full-length frames in `ui_kits/show-up/Flow 10 - Review content.html`; decisions of 17–18 Nov 2026)

## What this epic delivers

The review both people send after **every date that happened or should have happened**. It is where each person says, in their own words, whether they showed up, whether the other did, and how it went. The answers and the evidence 07a stored (check-ins, chat, every end) are what the automated check in flow 11 uses to decide each person's Show-up Rate.

**Nobody gets around it.** The review has no back, no close and no skip. Until it is sent, Search, Likes and Instant stay blocked and every app open returns to it. **There is no deadline: a person who never sends the review never searches again** (decided 18 Nov 2026).

Entry: the end of a date in 07a (Date 06 End date / Report, Date 07 Cancel, Date 08 the other side's screen, Date 09 the +2 h switch). Exit: **Send review → the Show-up Rate screen (flow 11)**, for everyone.

## Which review each person gets

The server picks the review from how the date ended and who the person is in it. One value set, `enums.json` §47 `review_variant`.

| How the date ended | Person who ended it (A) | The other person (B) |
|---|---|---|
| We met (Date 06) | `normal` — Review 01 | Date 08 `date-closed-positive` → `normal` — Review 01 |
| My date isn't showing up (Date 06) | `normal` — Review 01 (answers *No* for B → waiting branch, Review 02) | Date 08 `you-no-showed` → `claimed_no_show` — Review 03 |
| I don't feel comfortable → Head out now (Date 06) | `uncomfortable` — Review 05 | Date 08 `date-ended-discomfort` → `claimed_discomfort` — Review 03 |
| Cancel this date, the red link (Date 07) | `you_no_show` — Review 04 | `ScreenPartnerCancelled` — **no review** |
| Ended in the chat after "I can't make it today" (Date 02) | **no review** | **no review** |
| Nobody ended it, +2 h (Date 09) | `date-timed-out` → `normal` — Review 01 | same |
| I'm in danger | **parked** (`unsafe` reserved) | — |

## Stories

Split by **slice**, so each story is one pull request that Claude Code can build and test on its own. All five extend one component, `ScreenRating`; 04 and 05 reuse its shell.

| # | Story | Kit artboards | What it builds | Status |
|---|---|---|---|---|
| 01 | Rate the date — the review and the send | `rating` · `rating-full` · `rating-send-failed` | `ScreenRating` and `RatingSegment`, the normal review when both answer On time (place, time, vibe, charms), Send review and its failure state, the review store, the Search block, family O tracking | **ticketed 18 Nov 2026** · `tickets/01-rate-the-date.md` |
| 02 | Late and no-show answers | `rating-late` · `rating-noshow-inline` · kit frames *You were late* · *You didn't show up* | The follow-ups under the two attendance questions: how late, heads up, the waiting branch (no consequence card, 23 Nov 2026); answering No for yourself drops place, time, profile, vibe and charms | **ticketed 23 Nov 2026** · `tickets/02-late-noshow.md` |
| 03 | Claimed reviews | `rating-claimed-noshow(-full)` · `rating-claimed-discomfort(-full)` | Two hero payloads for B after Date 08, *Tell us your side*, no vibe or charms after a discomfort end | to write |
| 04 | YOU didn't show up | `rating-you-noshow(-full)` | The canceller's review: *Did you show up?* locked to No, the penalty, the Terms of Use link | to write |
| 05 | Ended by reporting — uncomfortable | `rating-uncomfortable(-full)` | A's review after Head out now: what made you uncomfortable, how it ended, what happens now, no penalty | to write |
| — | Ended by reporting — unsafe | `rating-unsafe(-full)` | **Parked** with I'm in danger | — |

**Build order:** 01 → 02 → 03; 04 and 05 any time after 01. **Release:** 01–03 ship together — the normal review is not complete without its branches. 04 and 05 ship with them if ready, otherwise their entry points stay on the old screens.

**Not in this epic:** the Show-up Rate screen and the automated check (flow 11) · what happens to free text (flow 11) · push and review reminders (notifications pass) · the Terms of Use page (legal backlog).

## Built once, not per screen

A second copy of any of these is a bug.

- **`ScreenRating`** — built by 01; 02 adds the branches, 03 the hero payloads. 04 and 05 reuse its shell (AppHeader without back, hero card, Why we ask, Send review, TabBar); nobody copies it
- **`WhatHappensNext`** — one card above Send review, content from the variant + answers (`whatHappensCase`). Built by 01; 02–04 add cases (23 Nov 2026)
- **`RatingSegment`** — the segmented question card, incl. the `locked` state 04 needs. Built by 01
- **The review store** — one record per person per date, the answers by branch, the free text kept apart. Built by 01; 02–05 add their fields
- **The Search block** — *ended, review pending* (Date 06's state) → *review sent*. Built by 01; 02–05 only send into it
- **Consumed, not built here:** `Phone` · `AppHeader` · `Card` · `Button` · `Icon` (`components/shared.jsx`) · the four-tab `TabBar` and its disabled state (Search 03) · the 07a evidence (check-ins, chat, ends)

## Flow-level rules — every story inherits these

**1. No way out but Send review.** No back, no close, no swipe-down; Android back does nothing. **Settings stays open** in the TabBar; Search, Likes and Instant are disabled with `Search reopens after your review and your Show-up Rate.`

**2. No deadline.** Until the review is sent, every app open returns to the review (or to the Date 08 / 09 screen if the review was not started). **A person who never sends it never searches again.** Reminders come with the notifications pass.

**3. A claim is not a verdict.** Nothing on a review says the other person *will* be penalised. Copy that names a consequence says the data is checked first. Flow 11 decides.

**4. Free text is stored, not read.** *Where did you meet?*, *When did you meet?* and *Tell us your side* are stored with the review. They are read only when the two reviews contradict each other, or when a person reaches the suspension threshold. **Never in analytics, never shown to the other person.** Every multi-line free-text field (*Tell us your side*, *Tell us what happened*) takes **250 characters max** (graphemes), with the Profile Prompts counter `n/250` inside the field, visible from the first character, amber at the cap (19 Nov 2026).

**5. Everyone goes to the Show-up Rate screen.** Send review → flow 11 for every variant. What that screen says per case is decided in flow 11.

**6. No gendered pronouns.** Never *she / he / her / his*; `{name}` or *they / them* instead (decided 18 Nov 2026; *they / them* allowed from 23 Nov 2026, Review 02).

**7. Hidden until real.** A question, link or block whose back end is not built ships hidden, not disabled.

**No absolute Y positioning, anywhere.** One scroll container per screen, nested flex columns, chrome on `env(safe-area-inset-*)`.

**Copy is final and lives in the stories.** Product terms: **Show Up** · **Show-up Rate** · **Check-In**.

## Data and legal

- **The review record:** answers, timestamps, user ID, date ID, variant. Kept with the 07a evidence for the Show-up Rate decision.
- **Free text:** internal only, read only when needed (rule 4).
- **The date record — kept at least 2 years** (19 Nov 2026, to be confirmed with legal): both user IDs · both Check-Ins with timestamp and location · Action chips used · end-of-date reason · both reviews incl. free text. Purpose: answer a user's data request (export) and keep proof when legally required. On the legal-page backlog (`matching-plan.md` §6).
- **Charms:** shown on the receiver's profile (Search 01 *Charms from past dates*) as a count per charm, **never with the giver's name**.

## Tracking

Family **O — Review & Rating** in `design_handoff_showup/tracking/events.json`, plus `screen_viewed` (family A). Registry **1.4.41** / taxonomy **1.4.34**. Screens §11: `review_rate_date` (01). Value sets: §47 `review_variant` · §48 `attendance` · §49 `minutes_band` · §50 `review_vibe` · §51 `charm_id`.

- `review_variant_shown` — respecified by 01: `date_id`, `variant` (§47), `end_reason` (§43)
- `rating_submitted` — server, respecified by 01: the answers by branch, no free text
- `review_field_locked_shown` — Review 04
- `rating_prompted` — the notifications pass
- **Retired by 01:** `rating_skipped` · `rating_dismissed`

Cite event names in every ticket; never describe them. Never run Jira's "improve description" over a pasted ticket.

## Device matrix

375 × 667 · 390 × 844 · 430 × 932. Check 375 × 667 first. Every review scrolls on every device; Send review is reached by scrolling.

## Dependencies

- **07a Date 06 / 07 / 08 / 09** — the ended state, `end_reason`, the screens that lead here
- **Search 03** — `TabBar` and its disabled state · **Search 01** — the profile's Charms from past dates
- **Flow 11** — the Show-up Rate screen after Send review, and the automated check
- **Legal** — the free-text and review retention statement; the Terms of Use page (Review 04)

## Definition of done — epic level

- [ ] Every ending in the table above lands each person on the right review, on all three devices
- [ ] No review can be left except by Send review; Settings works throughout
- [ ] A person who has not sent their review cannot search, like or go Instant — after any number of app restarts
- [ ] No free text reaches analytics or the other person
- [ ] `ScreenRating` and `RatingSegment` exist once each
- [ ] Every event fires per `events.json`, with no invented names

## Open — epic level

None of these blocks Review 01.

- **The Show-up Rate screen after Send review** — defined in flow 11.
- **Push and review reminders** — defined later (notifications pass). A user who never sends stays blocked (rule 2).
- **Terms of Use page** — to be written. Review 04's link ships hidden until it exists.
- **2-year retention of the date record** — to be confirmed with legal.
- **Show-up Rate display format** — final design in flow 11 and on the profile. **The review never shows a value or an amount**; *Why we ask* says the rate goes up and can go down, and what data is checked.

Closed 19 Nov 2026: free text is internal only, read only when needed · 250-character cap on review free text.

Decided 20 Nov 2026: **the Show-up Rate goes up and down.** A no-show penalty applies only when all four hold: no Check-In · the other person says no-show · no message sent before the date · the free text doesn't explain it. Anything short of that: no penalty until flow 11 sets the rules. Amounts and the full rules → flow 11.

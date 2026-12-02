# 10 · Review your date — handoff

Flow 10: the review both people send after a date in 07a ends. Epic: `tickets/00-epic.md` (routing table, flow rules, built-once inventory).

## Screens

| # | Screen | Reference file | Ticket | Spec sheet | Status |
|---|---|---|---|---|---|
| 01 | Rate the date — the review and the send (2 frames) | `screen-rating-reference.jsx` | `tickets/01-rate-the-date.md` | `spec-sheets/01-rate-the-date.png` | ticketed 18 Nov 2026 — not built |
| 02 | Late and no-show answers (6 frames) | `screen-rating-reference.jsx` | `tickets/02-late-noshow.md` | `spec-sheets/02-late-noshow.png` | ticketed 23 Nov 2026 — not built |
| 03 | Claimed reviews | `screen-rating-reference.jsx` | to write | — | — |
| 04 | YOU didn't show up | — | to write | — | — |
| 05 | Ended by reporting — uncomfortable | — | to write | — | — |
| — | Ended by reporting — unsafe | — | parked | — | — |

Split by slice so each ticket is one PR; 01–03 ship together.

## Flow rules (full text in the epic)

1. No way out but Send review; Settings stays open.
2. No deadline — a person who never sends the review never searches again (18 Nov 2026).
3. A claim is not a verdict: no review promises a penalty for the other person.
4. Free text is stored, read only on contradiction or at the suspension threshold, never in analytics.
5. Send review → the Show-up Rate screen (flow 11), for everyone.
6. No gendered pronouns — never she / he / her / his; *they / them* allowed (18 Nov 2026, narrowed 23 Nov 2026).
7. Hidden until real.

## Decided 18 Nov 2026

- No Premium make-good on the waiting branch — deleted.
- ~~Waiting-branch *What happens now*~~ — ⚠ *removed 23 Nov 2026 (Review 02): the waiting branch has no consequence card.*
- Charms stay; the profile shows a count per charm, never the giver. Search 01 sample data replaced.
- Flow 10 = five tickets on one component: 01 the review + the send · 02 Late / No branches · 03 claimed variants · 04 canceller · 05 uncomfortable. 01–03 ship together.
- Send failed reuses Date 06's `EndErrorBox`: "Couldn't send your review. Check your connection and try again."
- Tracking: family O respecified, registry 1.4.41 / taxonomy 1.4.34, §47–§51 new, `rating_skipped` · `rating_dismissed` retired.

## Decided 23 Nov 2026 — Review 02

- Both heads-up questions say "via Chat" and name {name}: *Did you reach out to {name} via Chat?* · *Did {name} reach out to you via Chat?* (also the waiting branch's first question). *Did they send you a heads up?* is gone.
- Rule 6 narrowed: *they / them* are allowed; *she / he / her / his* never.
- §49 bands have edges: up to 5 · 6–10 · 11–15 · more than 15 minutes. Labels unchanged.
- Nothing is pre-filled or locked from `end_reason`; every answer combination is accepted. Contradictions are flow 11's.
- Answering No for yourself shows no consequence note.
- **What happens next** — one card above Send review on every review, content from the variant + answers (`WhatHappensNext` + `whatHappensCase`). Cases: see again · no rematch · pending (01) · partner no-show · self no-show (02) · claimed no-show = self no-show · claimed discomfort = no rematch (03) · cancelled (04). Closing line always: "Send your review. Then check your Show-up Rate, and Search reopens." Replaces the deleted waiting-branch card.
- **Claimed discomfort has no Show-up Rate impact** by default; only no rematch.
- Neither showed up (both No): no waiting branch, but *Did {name} reach out to you via Chat?* is asked under Q2 → `partner_heads_up`.
- Tracking: registry 1.4.42 / taxonomy 1.4.35 — §49 edges, field labels; no event changed.

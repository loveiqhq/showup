# [Date 12] Account blocked or deleted during the date

**Parent:** [Epic] 07a Match & date confirmation — proof rework (8 Dec 2026) · **Type:** Story · **Priority:** Medium — rare case, with 08 and 09 in the epic's build order
**New story.**
**Blocked by:** Date 03 (I'm here state) · Date 06 (the ended state, per-date serialisation) · Date 07 (`ProofOutcome`, `proofRow`)
**Attachments:** `12-account-gone-spec-sheet.png` (frames A–C · callouts ①–③)

📎 **Reference implementation:** `design_handoff_showup/date/screen-account-gone-reference.jsx`. Load `screen-cancel-my-date-reference.jsx` (07) first.
Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css` · Rules: **`design_handoff_showup/showup-proof-rules.md` §8**
**Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing · on whether a date counts or is confirmed, `showup-proof-rules.md` wins over everything.

## Description

If **{name}'s account is blocked** (by our team) **or deleted** (through support or the store) while a date is on — from the match until the date ended — the server closes the date for the remaining person. They see one screen. Before the meet time the date is off and **doesn't count for anyone, even after an I'm here** (confirmed 30 Dec 2026). From the meet time it counts by **their own facts**: confirmed if they had tapped I'm here, otherwise it doesn't count. **No review.** Search opens at once.

And: **a person can't delete their own account in the app while a date is active** — that would be a free way out of a date.

**One screen, three cases** (`ScreenDateEndedAccountGone`):

| | Case | Title | You count |
|---|---|---|---|
| A | before the meet time (`beforeMeet`) | Your date is off. | doesn't count |
| B | from the meet time, you had tapped I'm here | Your date has ended. | ✓ confirmed |
| C | from the meet time, you hadn't (`youHere={false}`) | Your date has ended. | doesn't count |

## Decided before build (16 Nov – 16 Dec 2026)

- **Own facts, no review** (7 Dec): from the meet time, ✓ if you'd tapped I'm here (incl. being confirmed or a scan), else the date doesn't count. Before the meet time it never counts, even after an I'm here (30 Dec). Never "not confirmed" — it wasn't your fault.
- **Before the meet time the title is "Your date is off."** (16 Dec) — the date never happened.
- **Deleting your own account is refused while a date is active** (16 Nov, kept 16 Dec).
- **Warm, not technical** (16 Dec): the body opens with "We're sorry to tell you that…" and never says why the account is gone (blocked or deleted).
- **No pronouns in copy.**

## Layout

- **One full screen on `ProofOutcome`** (Date 07): clock badge, lilac, rows, flex spacer, one CTA. No back, no TabBar.
- **Replaces whatever is open** when the server closes the date — live if the app is open, else on the next open.

## What is not ours

- **Blocking accounts** (moderation tools) and **support / store deletion** — existing processes; this story only reacts to them.
- **Settings' layout** — designed later; the delete refusal uses the platform's standard alert.
- **Push copy** — notifications pass.

## Copy — final strings

`{name}` is the other person's first name.

**A (① ②):** `Your date is off.` · `We're sorry to tell you that {name}'s account is no longer active, so we had to cancel your date.` · rows `This date doesn't count for you.` · `Search is open again.` · CTA `Find your next date`
**B:** `Your date has ended.` · `We're sorry to tell you that {name}'s account is no longer active, so we had to close your date.` · rows `Your I'm here stays — this date counts as confirmed for you.` · `Search is open again.` · CTA `Find your next date`
**C:** as B, with the row `This date doesn't count for you.`
**Delete account refused (alert):** title `Your date is still on` · body `You can delete your account once your date with {name} has ended.` · button `OK`

## Behaviour

**Closing the date (server)** — when an account is blocked or deleted, for each of its dates that is still on (from the match until ended):
- close it inside Date 06's per-date serialisation: state **ended**, `end_reason account_gone`, `entry account_closed`;
- the remaining person's record: before the meet time **no date** (doesn't count), even with an I'm here; from the meet time **✓** if they had their own I'm here (or were confirmed, or scanned), else **no date** (doesn't count) — never "not confirmed";
- the blocked / deleted account's records for that date are not used;
- cancel the + 2 h job, close open suggestions, call-off requests and the chat;
- notify the remaining person (realtime; push copy later).
If the date already ended, nothing changes.

**The screen (client)** — A before the meet time, otherwise B or C by the facts. Shown live if the app is open (sheets, scanner, chat close), else on the next open. `Find your next date` → Search, open at once.

**Delete account (Settings)** — the server **refuses** account deletion while the user has a date that is on; the app shows the alert above. After the date has ended (any way), deletion works as today.

## Data

- On the date: `end_reason account_gone`, the end time, the remaining person's I'm here at that moment.
- No pair block is needed (the account is gone).

## Build inventory

- **Client:** `ScreenDateEndedAccountGone` (A / B / C) on `ProofOutcome`; the live switch; the delete-refused alert in Settings.
- **Server:** closing every open date of a blocked / deleted account (one transaction per date), the remaining person's record, cancelling jobs and open requests, refusing self-deletion during an active date.

## Acceptance criteria

- [ ] Blocking an account before the meet time shows A to the other person; the date doesn't count; Search opens
- [ ] Blocking after the meet time shows B to someone who had tapped I'm here (✓ in the record) and C to someone who hadn't (no date in the record)
- [ ] The screen appears live if the app is open; nothing of the date (chat, I'm here, End date) is reachable afterwards
- [ ] No review is offered in any case
- [ ] Deleting your own account during an active date is refused with the alert; after the date it works
- [ ] A date that had already ended is not touched
- [ ] Copy matches the strings above exactly; no pronouns
- [ ] **Evidence of done:** screenshots of **A–C** at 390 × 844 and the alert; one recording: block a test account during a date → the other phone switches to the screen.

## Tracking

Taxonomy **1.4.42 → 1.4.43** · registry **1.4.51 → 1.4.52** (in the attachment, `tracking/`). No new events.

| What | Event | Payload |
|---|---|---|
| The server closes the date | `date_ended` | `end_reason account_gone` (§43 **NEW value**), `entry account_closed` (§45 **NEW value**), `partner_checked_in` = the remaining person's I'm here, `checked_in_count`, `met_confirmed`, `minutes_vs_start`; no `ender_checked_in` |
| Screen shown | `screen_viewed` | `screen_id: "date_partner_account_gone"` (§11 **NEW**) |

- `date_ended` fires once per closed date, on success only.
- The delete refusal fires nothing new (the existing delete-account events fire only on a real deletion).
- **Never in a payload:** the blocked user's ID, the block reason, free text.

## Out of scope

Moderation tools and block reasons · what the blocked person sees · Settings' redesign · push copy.

## Dependencies

- **Before:** Date 03 · Date 06 · Date 07 (`ProofOutcome`).

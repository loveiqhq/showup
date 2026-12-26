# [Date 11] Call it off together — asking, answering, and what both people see

**Parent:** [Epic] 07a Match & date confirmation — proof rework (8 Dec 2026) · **Type:** Story · **Priority:** Highest — with 06 and 07 in the epic's build order
**New story.** It replaces the chat's **End the date** card and sheet (Date 02, 5 Nov) — retired 29 Nov.
**Blocked by:** Date 01 update (the hoisted Coordinate slot, the link-gone state) · Date 03 (I'm here state) · Date 07 (the cancel endpoint, `ProofOutcome`, the "had to cancel" screens)
**Blocks:** Date 02 update (the chat removes End the date and hosts this card) · Matching (the Match again answer)
**Attachments:** `11-call-it-off-together-spec-sheet.png` (frames A–L · callouts ①–⑮; violet = another story's UI, red = failure state)

📎 **Reference implementation:** `design_handoff_showup/date/screen-call-off-reference.jsx` — the code that renders the attached spec sheet, with the chat wiring as a verbatim excerpt. Read values from it rather than measuring the PNG. Load `screen-imhere-reference.jsx` (03), `screen-date-reference.jsx` (01), `screen-end-report-reference.jsx` (06) and `screen-cancel-my-date-reference.jsx` (07) first.
Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css` · Rules: **`design_handoff_showup/showup-proof-rules.md` §7**
**Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing · on whether a date counts or is confirmed, `showup-proof-rules.md` wins over everything.

## Description

Someone who can't make it today says so in the chat, then asks **{name}** to call the date off together. {name} decides:

- **Agree** → the date **counts for neither**, the chat closes, both see *You called it off together* and are asked privately whether they're open to matching again. Only a mutual Yes lets them see each other in Search again.
- **Keep the date** → the date stays. If the requester still can't come, the only way out is **Cancel my date** on the card — it counts against them (Date 07's cancel).
- **No answer by the meet time** → it counts as the **requester's cancel**.

This keeps the core promise: nobody leaves for free unless the other person agrees.

**Twelve frames, one ticket** (sample date 19:00, chat open from 17:30; the requester is "you", the other person is {name}):

| | Frame | Who · when | Artboard (`app.jsx`) |
|---|---|---|---|
| A | Offer | you sent *I can't make it today*, before the meet time | `chat-calloff-offer` |
| B | Request sent | you tapped Call it off together | `chat-calloff-waiting` |
| C | {name}'s chat, no request yet | {name} sent *I can't make it today*; seen from your side | `chat-calloff-receiver-before` |
| D | The request in {name}'s chat | {name} received your request | `chat-calloff-received` |
| E | The request on {name}'s Date screen | same request, hoisted card | `calloff-received-main` |
| F | {name} kept the date | your card after {name}'s Keep the date | `chat-calloff-declined` |
| G | Cancel my date — confirm | F → Cancel my date | `chat-calloff-cancel-confirm` |
| H | Cancel didn't go through | G failed | `chat-calloff-cancel-failed` |
| I | You kept the date | F → Keep the date, or G → Keep my date | `chat-calloff-kept` |
| J | Called off together | both, after Agree | `calloff-done` |
| K | …you'd tapped I'm here | the person with a ✓ | `calloff-done-here` |
| L | No answer by the meet time | the requester | `calloff-expired` |

After a cancel (G, or the expired request L), the requester's outcome and {name}'s *had to cancel* screen are **Date 07's** F / G / H.

## Decided before build (29 Nov – 10 Dec 2026)

- **From the chat only, after "I can't make it today", until the meet time** (29 Nov). Not before the chat opens (8 Dec) — before it, the ways out are Change meet time or Cancel my date.
- **Only the person who sent "I can't make it today" can ask** (10 Dec). {name} sees the message and waits; {name} decides by answering. (Kept as is — {name} already has the final say.)
- **One request per date** (10 Dec). After a decline and *Keep the date*, the offer never comes back.
- **Cancel my date on the declined card asks once** (10 Dec) with a short confirm sheet. No new message — {name} sees the *I can't make it today* message on *had to cancel*.
- **Agreed → counts for neither, the chat closes** (4 Dec). The cards only say the chat closes — never suggest exchanging numbers or another day.
- **A fact stands:** whoever had already tapped I'm here keeps the ✓, even after agreeing (8 Dec). The date still doesn't count for the other.
- **Match again** (4 Dec): each person is asked privately, *Yes · No*. Only a mutual Yes lets them appear to each other in Search again (counts as `would_meet_again`, `matching-plan.md` rule 6). No, or no answer, = not again. Neither ever sees the other's answer.
- **No answer by the meet time = the requester's cancel** — 1 date not confirmed, never matched again; {name} sees *had to cancel* with the *I can't make it today* message.
- **Sending "I can't make it today" removes the sender's red Cancel my date link for good** (8 Dec, built in Date 01). A plain chat message ("running late") doesn't.

## Retire — remove from the build

- The chat's **End the date** card (`EndDateCard`) and **End the date** sheet (`EndDateSheet`), and the screen they led to (`ScreenPartnerCancelled viaChat`). Date 02's update removes them from the chat; this story replaces their job.
- `date_ended_in_chat` is **no longer fired** from the chat (see *Tracking*).

## Layout — read this before building

- **`CallOffCard` is one card in the chat thread** with five modes: offer · waiting · received · declined · kept. It changes in place — never a second card — scrolls with the thread, and is revealed when it changes.
- **The Date screen** shows the request to {name} in Date 01's **hoisted Coordinate slot** (E). Same request, same answers, from either place.
- **G / H are one `ModalShell` bottom sheet** over the chat. The error box sits above the buttons; buttons keep order, size and label.
- **J–L are full screens** on Date 07's `ProofOutcome`. The Match again card sits between the rows and the CTA.

## What is not ours

- **The chat** (thread, dock, chips, the *I can't make it today* guide) — Date 02; its update adds this card and removes End the date.
- **The hoisted slot and the link-gone line** — Date 01.
- **The cancel endpoint, `ProofOutcome` and the *had to cancel* screens** — Date 07.
- **Push copy** for the request, the answer and the expiry — notifications pass.

## Copy — final strings

`{name}` is the other person's first name. `{meet}` is the latest **agreed** meet time.

**A · Offer (① ②):** `Not meeting today?` · `Call it off together — if {name} agrees, it won't count for either of you, and this chat closes. No answer by {meet} counts as your cancel.` · button `Call it off together`
**B · Waiting (③):** `You asked to call it off together` · `Waiting for {name}. Once {name} agrees, this chat closes. No answer by {meet} counts as your cancel.`
**D · Request in the chat (⑤ ⑥):** `{name} asks to call it off together` · `If you agree, it won't count for either of you, and this chat closes. No answer by {meet} counts as {name}'s cancel.` · `Keep the date` · `Agree`
**E · Request on the Date screen (⑦):** tag `CALL IT OFF?` · `needs your answer · {time}` · `{name} can't make it today and asks to call the date off together. If you agree, it won't count for either of you, and your chat with {name} closes.` · `No answer by {meet} counts as {name}'s cancel.` · `Keep the date` · `Agree`
**F · Declined (⑧):** `{name} wants to keep the date` · `The date stays at {meet}. If you still can't make it, you can cancel your date.` · `Keep the date` · `Cancel my date`
**G · Confirm (⑨):** `Cancel your date?` · `{name} wants to keep the date. If you cancel now, {name} sees your “I can't make it today” message.` · `Counts as one of your last 5 dates, not confirmed.` · `Keep my date` · `Cancel my date` · `This can't be undone — your date is off and you and {name} won't see each other in Search again.`
**H · Failed (⑩):** `Couldn't cancel the date. Check your connection and try again.`
**I · Kept (⑪):** `You kept the date — {meet} stays.`
**J / K · Called off together (⑫ ⑬ ⑭):** `You called it off together` · `Your chat with {name} is closed.` · J row `This date doesn't count for either of you.` · K row `Your I'm here stays — this date counts as confirmed for you.` · row `Search is open again.` · `Are you open to matching with {name} again in the future?` · `Yes` · `No` · `{name} won't see your answer. You'll only match again if you both say yes.` · CTA `Find your next date`
**L · No answer (⑮):** `No answer from {name}` · `{name} didn't answer by {meet}, so the date counts as your cancel.` · rows `Counts as 1 of your last 5 dates, not confirmed.` · `You and {name} won't see each other in Search again.` · `Search is open again.` · CTA `Find your next date`

## Behaviour

**The offer (A)**
- Shown in the sender's thread once they have sent *I can't make it today* (Date 02's chip, after its guide), **only to the sender**, until the meet time, and only if no request was made for this date yet. {name}'s thread shows the message only (C).
- Hidden from the meet time on. Never shown before the chat opens.
- `Call it off together` stores the request (server) → B. Inert while sending; a failure shows the chat's standard send error on the card and retries.

**Waiting (B)** — no buttons. The request stays open until {name} answers or the meet time passes.

**The request for {name} (D, E)**
- Shown in {name}'s chat (D) and as the hoisted card on {name}'s Date screen (E). Answering in one place updates the other.
- `Agree` → called off together (below). `Keep the date` → the requester's card turns to F; {name}'s card shows *You kept the date — {meet} stays.*
- Both answers are server requests; the buttons are inert while sending. If the meet time passes first, the server refuses and both sides see the expired outcome.

**Called off together (J / K)** — on Agree, the server in one transaction: marks the date **called off** · neither person gets a counted date, except a ✓ already earned by I'm here (K) · closes the chat · closes any open time suggestion · cancels the + 2 h close · both land on J (or K). Search, Likes and Instant open at once. **No review.**
- **Match again:** `Yes` / `No` is a toggle until the person leaves the screen; the answer is stored when tapped and can't be changed afterwards. Only a mutual Yes lifts the Search block between the two. No answer = No.

**Declined (F)**
- `Keep the date` → I. The date goes ahead normally (I'm here, End date…). **The offer never comes back.**
- `Cancel my date` → G.

**Confirm (G / H)**
- `Keep my date` or the scrim → closes the sheet → I (the requester chose to keep the date).
- `Cancel my date` → Date 07's cancel endpoint with `entry calloff_card` and the *I can't make it today* message as the message. Both buttons inert while it runs; a failure shows H and retries.
- On success: Date 07's outcomes — the requester on *Date cancelled*, {name} on *{name} had to cancel* (or the confirmed variant if {name} had tapped I'm here). Never matched again.

**No answer by the meet time (L)** — the server's job at the meet time cancels the date with `entry calloff_expired` (Date 07's rules: requester 1 date not confirmed, {name} doesn't count unless {name} had tapped I'm here, never matched again). The requester lands on L; {name} on Date 07's *had to cancel* with the *I can't make it today* message.

**Simultaneous actions** — the first write to reach the server wins (an Agree vs the expiry at the meet time, a cancel vs an Agree). The losing request is refused and that person sees the winning outcome.

## Data stored

- **On request:** requester, timestamp, deadline (= the agreed meet time).
- **On answer:** agree / keep, where it was answered, timestamp.
- **On called off:** called-off state, both people's I'm here at that moment, chat closed.
- **Match again:** each person's answer, private. Read only by matching (mutual Yes → no Search block).
- **On cancel (card or expiry):** stored by Date 07's endpoint.

## Build inventory

- **Client:** `CallOffCard` (five modes, sender-only offer) in the chat thread; the request on the Date screen through Date 01's `CoordinateModule` calloff branch; `CallOffCancelSheet`; `ScreenCalledOffTogether` + `MatchAgainQuestion`; `ScreenCallOffExpired`; routing to Date 07's outcomes after a cancel.
- **Server:** the request (one per date, only by the sender of *I can't make it today*, until the meet time) · the answer (agree / keep, before the meet time) · called-off in one transaction (state, records, chat closed, suggestions closed, + 2 h job cancelled) · the expiry job at the meet time (calls Date 07's cancel with `calloff_expired`) · the Match again store and the mutual-Yes rule in the Search filter.
- **Remove:** the End the date card / sheet / screen (with Date 02's update).

## Acceptance criteria

- [ ] After sending *I can't make it today*, **only the sender** sees the offer; {name}'s chat shows the message only
- [ ] No offer before the chat opens or from the meet time on; a second request for the same date is impossible
- [ ] Call it off together shows B; {name} sees the request in the chat **and** on the Date screen; answering in one place updates the other
- [ ] Agree → both on J (K for whoever had tapped I'm here); the chat is closed; neither record counts the date except an earned ✓; Search opens at once; no review
- [ ] Match again: only a mutual Yes lets the two see each other in Search again; Yes + No, No + No and no answer keep them apart; neither sees the other's answer
- [ ] Keep the date → the requester sees F; Keep the date on F (or Keep my date on G) → I, and the offer never returns
- [ ] Cancel my date on F opens G; G's Cancel my date cancels through Date 07's endpoint; both land on Date 07's outcomes with the *I can't make it today* message shown to {name}; a failure shows H and retries
- [ ] No answer by the meet time → the requester on L, {name} on *had to cancel*; records as Date 07's cancel
- [ ] The server refuses: a request from the person who didn't send *I can't make it today* · a second request · a request or answer from the meet time on
- [ ] Simultaneous Agree / expiry or Agree / cancel ends in one outcome only
- [ ] The chat no longer shows End the date anywhere
- [ ] No pronoun in any string; copy matches the strings above exactly
- [ ] **Evidence of done:** screenshots of **A–L** at **375 × 667, 390 × 844 and 430 × 932** — 36 images. Plus three recordings on two phones: (1) can't make it → request → Agree → both on J, Match again Yes + Yes → both visible in Search; (2) request → Keep the date → Cancel my date → confirm → Date 07's outcomes; (3) request → no answer until the meet time → L and *had to cancel*.

## Tracking

Taxonomy **1.4.41 → 1.4.42** · registry **1.4.47 → 1.4.48** (both in the attachment, `tracking/`). **Five new events**; `event_count` **305 → 310**.

| What | Event | Payload |
|---|---|---|
| Request stored | `calloff_requested` | **NEW, server** · `date_id`, `minutes_before_start` |
| Request answered | `calloff_answered` | **NEW, server** · `date_id`, `answer` (§56 `agree` · `keep`), `entry` (§57 `chat` · `date_screen`), `minutes_to_deadline` |
| Called off together | `date_called_off` | **NEW, server** · `date_id`, `requester_checked_in`, `partner_checked_in`, `minutes_before_start` |
| G opens | `calloff_cancel_confirm_shown` | **NEW, client** · `date_id`, `minutes_before_start` |
| Cancel from G / expiry | `date_cancelled` | Date 07's event · `entry` §55 **`calloff_card`** / **`calloff_expired`** |
| Match again answered | `match_again_answered` | **NEW, server** · `date_id`, `answer` (`yes` · `no`) |
| J / K shown | `screen_viewed` | `screen_id: "date_called_off"` (§11 **NEW**) |
| L shown | `screen_viewed` | `screen_id: "date_calloff_expired"` (§11 **NEW**) |

**Rules for this story**
- `calloff_requested` fires once per date. `calloff_answered` fires once per request. Neither fires on a refused or failed write.
- `date_called_off` fires once, on server success only. It is **not** `date_cancelled` and **not** `date_ended`.
- No answer by the meet time fires **no** `calloff_answered`; the server's `date_cancelled` (`calloff_expired`) records it.
- `match_again_answered` fires once per person per date, when the answer is stored. No answer fires nothing.
- `Keep my date` / scrim on G, and `Keep the date` on F, fire nothing beyond what's listed.
- **Must not fire:** `date_ended_in_chat` (retired with End the date) · `cancel_guard_shown` (that's Date 07's big sheet, not G).
- **Never in a payload:** free text (the *I can't make it today* message), coordinates, place, {name}'s user ID.

**Tracking acceptance criteria**
- [ ] One `calloff_requested` per date, only from the sender of *I can't make it today*
- [ ] `calloff_answered` carries `entry date_screen` when answered on the Date screen and `chat` in the chat
- [ ] Agree fires `date_called_off` once, with both I'm here booleans
- [ ] The card's cancel fires `calloff_cancel_confirm_shown` then `date_cancelled` with `entry calloff_card`; the expiry fires `date_cancelled` with `entry calloff_expired`
- [ ] `match_again_answered` fires once per person; J / K and L fire their `screen_viewed`

## Out of scope

The chat itself and its chips (Date 02) · Change meet time (Date 05) · Cancel my date from the red link (Date 07) · End date and Report (Date 06) · push copy (notifications pass) · the ranking weight of `would_meet_again` (Matching 01).

## Dependencies

- **Before:** Date 01 update (slot, link-gone) · Date 03 (I'm here) · Date 07 (cancel endpoint with `entry`, outcomes, `ProofOutcome`) · Date 06 (`EndErrorBox`).
- **With / after:** Date 02 update (hosts the card, removes End the date) · Matching (mutual-Yes rule in the Search filter) · Date 09 (an ended / called-off date is skipped by the + 2 h close).

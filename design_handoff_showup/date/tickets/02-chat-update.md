# [Date 02] Coordinate chat — update for the proof rework

**Parent:** [Epic] 07a Match & date confirmation — proof rework (8 Dec 2026) · **Type:** Story · **Priority:** High — after 08, 09, 12 in the epic's build order
**Updates:** [Date 02] Coordinate chat — tutorial, chat, and ending the date from it (17 Nov 2026), **as built**. Only what is named here changes; everything else stays exactly as built.
**Blocked by:** Date 03 (I'm here) · Date 11 (the Call it off card and its sheet) · Date 01 update (the red link reads the chat's "I can't make it today")
**Attachments:** `02-chat-update-spec-sheet.png` (frames A–G · callouts ①–⑧; violet = another story's UI)

📎 **Reference implementation:** `design_handoff_showup/date/screen-chat-update-reference.jsx` — only the parts that changed. Load `screen-imhere-reference.jsx` (03), `screen-cancel-my-date-reference.jsx` (07) and `screen-call-off-reference.jsx` (11) first; everything else comes from the 17 Nov chat reference you built from.
Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css` · Rules: **`design_handoff_showup/showup-proof-rules.md` §3, §7**
**Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing · on whether a date counts or is confirmed, `showup-proof-rules.md` wins over everything.

## Description

The chat stays as built — tutorial, chip grid and dock, thread, sending, errors. The proof rework changes six things in it:

1. **End the date in the chat is gone.** After "I can't make it today", Date 11's **Call it off together** card takes its slot.
2. **The chat opens at meet − 1:30 only.** A check-in no longer opens it early.
3. **Change location is gone** (the place never changes). **Change meet time** shows only while a time change is possible.
4. **I arrived runs I'm here** (Date 03) inside the I'm here window, before your own I'm here. Otherwise it's an ordinary chip.
5. **I can't make it today is hidden** from the meet time on and after your own I'm here — never a chip that leads nowhere.
6. **The cancel guide** drops its "move it to later today" advice when no time change is possible.

**Seven frames** (sample date 19:00, chat open from 17:30):

| | Frame | When | Kit |
|---|---|---|---|
| A | Start — no Change location | chat open, no message yet | `<ScreenChatEntry/>` |
| B | I arrived inside the window | 18:50–19:30, before your I'm here | `<ScreenChatEntry time="18:56" initialCheckInPopup="qr"/>` |
| C | I can't make it today — guide | time change still possible | `<ScreenChatOpen initialKey="cancel"/>` |
| D | …after meet − 0:45 | no time change possible | `<ScreenChatOpen initialKey="cancel" changeClosed/>` |
| E | Call it off card in the thread | after your "I can't make it today" message | `<ScreenChatOpen initialKey={null} seed={[…]}/>` — **Date 11's card** |
| F | From the meet time | meet time passed, or after your own I'm here | `<ScreenChatOpen initialKey={null} pastMeet/>` |
| G | Early suggestion — first card | a suggestion from before the chat opened, still open | `<ScreenChatChange role="receiver" stage="early"/>` — **Date 05's card** |

## Decided before build (29 Nov – 18 Dec 2026)

- **End the date in the chat is retired** (29 Nov). Leaving from the chat is Call it off together (Date 11): only the sender of "I can't make it today" can ask, until the meet time; agreed = counts for neither.
- **Call it off together only until the meet time** (29 Nov, confirmed 18 Dec): after that a missed date is a no-show, not a cancellation.
- **So "I can't make it today" is hidden from the meet time on** — and **after your own I'm here** (you're there). Sending it would remove your Cancel my date link (Date 01) and leave no way out (18 Dec).
- **No place change** → the Change location chip is removed (rule 3).
- **Change meet time** follows the time-change rule: before meet − 0:45, neither person has tapped I'm here, a later slot exists. One check, shared with Date 01 and Date 05.
- **I arrived runs I'm here only inside meet − 10 … meet + 30** (18 Dec). Outside the window it posts its draft like any chip — I'm here can't run then.
- **The chat opens at meet − 1:30 only** (8 Dec) — I'm here starts at meet − 10, after the chat is open.
- **Sending an "I can't make it today" message** removes the sender's red Cancel my date link for good (8 Dec, built in Date 01). A plain message doesn't.

## Retire — remove from the build

- **End the date** card (`EndDateCard`), sheet (`EndDateSheet`), its error state (K) and both outcome screens (G "You ended the date", H what the match sees — `ScreenPartnerCancelled viaChat`).
- The **early chat unlock on a check-in** (16 Nov).
- The **Change location** chip (grid and dock).
- **I arrived** running the old check-in gate (`useArrivedGate` with check-in / guard / Undo).
- Events and values under *Tracking*.

## Layout

- Nothing moves. The chip grid (B) and dock (C) keep their sizes; a hidden chip simply leaves the 2-column grid one cell shorter — no gap, no placeholder.
- **Date 11's card** sits exactly where the End the date card was: at the foot of the thread, hidden while "I can't make it today" is the selected chip (the guide takes the slot).
- **Date 05's early card (G)** is the first item in the thread, above any message.

## What is not ours

- **The Call it off card, its sheet and outcomes** — Date 11. **The suggestion card and picker** — Date 05. **I'm here and its sheets** — Date 03. **The red link** — Date 01.

## Copy — final strings

Only the changed strings; everything else stays as built.

**Cancel guide, second paragraph (④ ⑤):**
- while a time change is possible: `Better still: move it to later today instead of cancelling. If that doesn't work, call it off together so you can both search again. The chat closes once you both agree.` (as built)
- when no time change is possible: `Then call it off together so you can both search again. The chat closes once you both agree.`

No other copy changes. Chip labels stay: `I'm on my way` · `I arrived` · `I can't spot you` · `When will you arrive?` · `Change meet time` · `I'm running late` · `I can't make it today`.

## Behaviour

**Opening** — the chat opens at **meet − 1:30** of the latest agreed time, for both, and only then. Everything else about opening (tutorial once per date and user, entry points) stays.

**Which chips show** (grid on A and dock on C — same rule):

| Chip | Hidden when |
|---|---|
| Change meet time | from meet − 0:45 · after either person's I'm here · no later slot in {name}'s availability · from the meet time |
| I can't make it today | from the meet time · after your own I'm here |
| all others | never |

Re-evaluate when the chat opens and when the clock passes meet − 0:45 or the meet time while it's open. A chip that disappears while selected clears the selection (the field keeps its text).

**I arrived**
- **Inside the I'm here window** (meet − 10 … meet + 30) **and before your own I'm here:** runs Date 03's I'm here (locating → code / error sheets). No message is sent. After it succeeds, the chip behaves like any chip.
- **Otherwise:** an ordinary chip — selects, fills its draft, sends on Send.

**I can't make it today** — as built (no draft, guide, locked until Got it), with the guide's second paragraph chosen by whether a time change is still possible. Sending it stores the message with reason `cant_make_it`; the server marks the sender's Cancel my date link gone (Date 01) and offers the sender the Call it off card (Date 11).

**Call it off card** — Date 11 builds it; this story renders it in the End the date slot and closes the chat when the date is called off (both land on Date 11's outcome).

**Early suggestion (G)** — when the chat opens and a time suggestion made before it is still unanswered, Date 05's card is the first item in the thread (as on Date 05's canvas "Change · 4b").

**Chat after the date ends** — any end (06, 07, 09, 11, 12) closes the chat; the outcome screen replaces it live.

## Build inventory

- **Client:** the chip visibility rule (`chatReasonsVisible`) in grid and dock; I arrived → I'm here inside the window (`useArrivedGate` with `windowOpen`); the guide's second paragraph (`changeOpen`); Date 11's card in the old End date slot; Date 05's early card first in the thread.
- **Server:** the chat opens on time only; "I can't make it today" marks the sender's link gone and makes them the call-off requester; the change-allowed check (shared).
- **Remove:** everything under *Retire*.

## Acceptance criteria

- [ ] The chat opens at meet − 1:30 and never earlier, also when someone taps I'm here
- [ ] There is no End the date card, sheet or outcome in the chat; after an "I can't make it today" message only the sender sees Date 11's offer card
- [ ] Change location appears nowhere
- [ ] Change meet time is hidden from meet − 0:45, after either I'm here, with no later slot, and from the meet time
- [ ] I can't make it today is hidden from the meet time and after your own I'm here (check both, also with the chat open when the clock passes the meet time)
- [ ] I arrived inside the window, before your I'm here, starts I'm here and sends nothing; outside the window it posts its draft
- [ ] The cancel guide shows the "move it to later today" paragraph only while a time change is possible
- [ ] A suggestion made before the chat opened is the first card in the thread
- [ ] Any end of the date closes the chat and shows the outcome
- [ ] **Evidence of done:** screenshots of **A–F** at 375 × 667 and 390 × 844; one recording: send "I can't make it today" at 17:45 → the offer card appears for the sender only → the red link on the Date screen is gone.

## Tracking

Taxonomy **1.4.43 → 1.4.44** · registry **1.4.52 → 1.4.53** (in the attachment, `tracking/`). `event_count` **310 → 308**.

**Value changes — read these:**
- **RETIRED (removed):** `end_date_sheet_opened` and `date_ended_in_chat`. ⚠ An emitter written for 17 Nov still compiles — remove it. Do not reuse the names.
- §11 **`date_ended_in_chat` RETIRED** — do not send this `screen_id`.
- §40 **`change_place` RETIRED**.
- `action_chip_used` fires only for chips that are visible; `arrived` inside the window fires `action_chip_used` and then Date 03's I'm here events (no `message_sent`).

Everything else in family L stays as built (`chat_opened`, `message_sent`, `message_received`, `cancel_guide_acknowledged`, `chat_closed`). The call-off events are Date 11's (`calloff_requested` …).

**Tracking acceptance criteria**
- [ ] `end_date_sheet_opened`, `date_ended_in_chat` and `change_place` are never sent
- [ ] I arrived inside the window fires `action_chip_used` (`arrived`) followed by `arrival_confirm_submitted`, and no `message_sent`

## Out of scope

The Call it off card and outcomes (11) · the suggestion card and picker (05) · I'm here (03) · push copy (notifications pass).

## Dependencies

- **Before:** Date 03 · Date 11 · Date 01 update.
- **With:** Date 05 update (the early card, the shared change-allowed check).

# [Date 05] Change meet time — update for the proof rework

**Parent:** [Epic] 07a Match & date confirmation — proof rework (8 Dec 2026) · **Type:** Story · **Priority:** High — after Date 02 update in the epic's build order
**Updates:** [Date 05] Change meet time and place — pickers, suggestions, answer, expiry (10 Nov 2026), **as built**. Only what is named here changes; everything else stays exactly as built.
**Blocked by:** Date 01 update and Date 02 update (both built — they already read `change_allowed`, which this story now defines)
**Attachments:** `05-change-update-spec-sheet.png` (frames A–H · callouts ①–⑩)

📎 **Reference implementation:** `design_handoff_showup/date/screen-change-update-reference.jsx` — the time picker, suggestion card and chat states as they are now (the place picker is removed from it). Load `screen-date-reference.jsx` (01), `screen-chat-update-reference.jsx` (02) and `screen-cancel-my-date-reference.jsx` (07) first.
Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css` · Rules: **`design_handoff_showup/showup-proof-rules.md` §2**
**Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing · on whether a date counts or is confirmed, `showup-proof-rules.md` wins over everything.

## Description

The time picker, the suggestion card, the request card on the Date screen and the expiry stay as built. The proof rework changes five things:

1. **The place never changes.** Everything about changing the place is removed — client and server.
2. **The deadline is meet − 0:45** (was − 0:30): for answering, for expiry, and for when Change meet time disappears.
3. **Keep the original** is a third answer on the suggestion card in the chat. Both people get a line in the chat.
4. **The binding copy is shorter**: `{time} stays unless {name} agrees by {deadline}.` — no "no-show" sentence any more.
5. **This story now defines `change_allowed`** on the server — the one value Date 01 and Date 02 already read to show or hide Change meet time.

Plus a one-off at launch: a place suggestion that is still open expires with a chat line.

**Eight frames** (sample date 19:00, chat opens 17:30, Leonie free until 22:00):

| | Frame | When | Kit |
|---|---|---|---|
| A | Time picker | Change meet time tapped | `<ScreenChatChange initialSheet="time" initialPick="19:30"/>` |
| B | Received in the chat | {name}'s suggestion, open | `<ScreenChatChange role="receiver"/>` |
| C | You kept the original | after your Keep the original | `<ScreenChatChange role="receiver" stage="kept"/>` |
| D | Requester sees: kept | after {name}'s Keep the original | `<ScreenChatChange stage="kept"/>` |
| E | Expired | not answered by meet − 0:45 | `<ScreenChatChange stage="expired"/>` |
| F | Their request, chat locked | before meet − 1:30 | `<ScreenMatchCoord checkInFlow earlyChange coordUnread={{ request }} change={{ by: 'them' }}/>` |
| G | First card when the chat opens | request still open at meet − 1:30 | `<ScreenChatChange role="receiver" stage="early"/>` |
| H | Open place suggestion at launch | one-off, at release | `<ScreenChatChange stage="place-retired"/>` |

## Decided before build (1 – 28 Dec 2026)

- **No place change** (1 Dec, rule 3). The meeting point is set at the match and never changes.
- **Deadline meet − 0:45** (1 Dec, was − 0:30), counted from the **binding** time, never the suggested one.
- **Keep the original** (29 Nov) — only on the suggestion card in the chat. The Date screen's request card keeps **Open chat · I agree** (chat open) or **Suggest another · I agree** (chat locked) — no Keep the original there (28 Dec): the chat always opens (meet − 1:30) before the deadline (meet − 0:45), so it is always reachable.
- **Keep the original posts a line for both** (28 Dec): `You kept {time}.` / `{name} kept {time}.`
- **No limit** on how often the time changes (28 Dec). Every change needs agreement, is later the same day and fits the other person's availability; meet − 0:45 ends it.
- **Latest suggestable time = end of the other person's availability − 30 min** (28 Dec): the 30-minute date has to fit. This is what the built server already does (the old ticket said "availability end − 0:30"); the kit picker had − 45 by mistake and is fixed.
- **A request made before the chat opens** and still open at meet − 1:30 becomes the **first card in the chat**, with one line (6 Dec).
- **Open place suggestions at launch** (28 Dec) expire with `Place changes are no longer possible, so {place} stays.` — only in dates that had one.
- **"After either I'm here"** stays in `change_allowed` as built in Date 01 / 02. It can't trigger (I'm here opens at meet − 10, after the − 0:45 cutoff) — don't remove it, don't build anything new for it.

## Retire — remove from the build

- **Place picker** (`PlaceChangeSheet`, frame B of the 10 Nov ticket), its failure states **M** (Places couldn't load) and **N** (No place found), the place search.
- **Place suggestions**: place suggestion cards, `Meeting place is now {venue}`, the place variant of the request card and of the purple card's waiting line.
- **Server:** the Places proxy and its key, the place list ordered from the binding place, place suggestions in the suggestion store, the place deadline recompute after an agreed time.
- **Copy:** every "no-show" sentence in this story (binding note, card).
- The **meet − 0:30** deadline (now − 0:45).
- Events and values under *Tracking*.

The Change location chip and tile are already gone (Date 01 / 02 updates).

## Layout

- Nothing moves. **Keep the original** ④ is a quiet text button centred under **Suggest another · I agree** inside the card — 40 high, 13.5 / 700, muted. Values in `ChangeSuggestionCard`.
- **Kept** ⑤ and **retired** ⑩ cards use the existing greyed state (whole card .55, like Expired and Replaced) with one muted line, 12.5 / 600.
- The new lines ⑥ ⑨ ⑩ are Date 02's `SystemLine` with the clock icon.

## What is not ours

- **The chat, its thread, dock and `SystemLine`** — Date 02. **The Date screen, the request card's slot, the purple card** — Date 01. **The Cancel my date sheet** — Date 07 (it opens this picker).
- Push delivery and push copy — notifications pass.

## Copy — final strings

`{name}` is the match's first name. `{time}` is the binding meet time. `{deadline}` is binding meet time − 0:45. `{latest}` is the last slot the server returns.

**Changed:**

| Where | Was | Now |
|---|---|---|
| A · picker, third line | `{name} has to agree by {deadline}, so you both still arrive on time. If not, {time} stays binding.` | `{name} has to agree by {deadline}, so you both still arrive on time. If not, {time} stays.` |
| Binding note (A footer, your card, purple card) ③ | `{time} at {place} stays binding unless {name} agrees by {deadline}. Not showing up there counts as a no-show.` | `{time} stays unless {name} agrees by {deadline}.` |
| Their card / request card, deadline box ② | `Until you agree, {time} at {place} stays binding. Not being there counts as a no-show.` | `Until you agree, {time} stays.` |
| Expired line ⑦ | `No answer by {deadline} — {time} at {place} stays.` | `No answer by {deadline} — {time} stays.` |

**New:**
- Button ④: `Keep the original`
- Kept card ⑤: `You kept the original` (the one who tapped) · `{name} kept the original` (the requester)
- Kept line ⑥: `You kept {time}.` · `{name} kept {time}.`
- First card at unlock ⑨: `Messaging opened at {opensAt} — answer {name}'s suggestion here or on the main screen.`
- Place retired ⑩: card `No longer possible` · line `Place changes are no longer possible, so {place} stays.`

**Unchanged:** `Suggest a new time` · `Your current meet time: {time}` · `Choose a time within {name}'s availability. Latest possible meet time: {latest}.` · `Pick a time` → `Suggest {slot}` · `Cancel` · `Waiting for {name}` · `Answer by {deadline}` · `Suggest another` · `I agree` · `Agreed · {time}` · `Replaced by a new suggestion` · `Expired · not agreed by {deadline}` · `Meet time is now {time}` · `Waiting for {name} to agree` · `You suggested {value}` · `Changed · was {original}` · `Messaging opens at {opensAt}` · the K and L error lines.

## Behaviour

**`change_allowed` (server, defined here)** — true only while all hold:
- it is before **binding meet − 0:45**;
- neither person has tapped I'm here (as built — can't trigger, see *Decided*);
- **a later slot exists**: a 15-min start time after the binding time with **slot + 30 min ≤ end of {name}'s availability** that day.

Date 01's pill, Date 02's chip, the chat's cancel guide (Date 02) and Date 07's "Change meet time" on the Cancel my date sheet all read this one value. The client never computes it. Re-evaluate on every date payload and when the clock passes meet − 0:45.

**Time picker (A)** — as built, time only. The server's slot list uses the same rule as above; the latest is `{latest}`. Opened from Date 07's sheet, sending returns straight to the Date screen.

**Answering** — in the chat card (B), three answers:
- **I agree** — as built.
- **Suggest another** — as built (replaces the open suggestion, roles swap).
- **Keep the original** — the server closes the suggestion as **kept**: the original stays binding, the card turns greyed with ⑤, and the line ⑥ is posted for both. The request card on the Date screen and the requester's waiting line clear. No push in this story.

On the Date screen's request card nothing changes: **Open chat · I agree** (chat open), **Suggest another · I agree** (chat locked, F).

**Expiry (E)** — the job runs at **binding meet − 0:45**. A kept or replaced suggestion never expires.

**First card at unlock (G)** — when the chat opens at meet − 1:30 and a request from before is still open, its card is the first item in the thread, followed by line ⑨. Answering works as in B.

**Launch clean-up (H)** — once, when this story ships: every **open place suggestion** is closed as **retired**. Its card shows ⑩ and the line ⑩ is posted in that date's thread (if the chat isn't open yet, it's there when it opens). The original place stays. Dates without an open place suggestion see nothing. No push.

**What an agreed time moves** — everything reads the **latest agreed** time, from one binding time on the server: the purple card, the chat header, `Starts in`, the chat unlock (meet − 1:30; an open chat never re-locks), the I'm here window (Date 03), the Call it off together deadline (Date 11), End date's `From {meet}` (Date 06), the automatic close at + 2 h (Date 09), and the next `change_allowed` / deadline. Nothing reads the original time.

**Races** — Keep the original, I agree or Suggest another on a suggestion that is no longer pending (agreed, kept, replaced or expired a moment earlier) is rejected by the server; the card re-renders in its real state. No toast, no event.

## Data

- **Suggestion status:** `pending` · `agreed` · `kept` (**new**) · `replaced` · `expired` · `retired` (**new**, launch clean-up only). Kept and retired store an `answered_at` timestamp like agreed.
- Existing place suggestions stay in the store as evidence; only their status changes.

## Build inventory

- **Client:** Keep the original on the thread card; the kept and retired card states; the kept, first-card and retired lines; the four copy changes; remove the place picker, M, N and every place variant.
- **Server:** `change_allowed` and the slot list rule; deadline − 0:45 (answer, expiry job, cutoff); the `kept` answer and its line for both; the first-card line at unlock; the launch clean-up job; remove the Places proxy, place suggestions and the place deadline recompute.
- **Not built here:** the chat and dock (02) · the Date screen (01) · the Cancel my date sheet (07) · push copy.

## Acceptance criteria

- [ ] Nothing in the app can suggest, show or agree a new place; the Places proxy is gone
- [ ] The deadline is **binding meet − 0:45** everywhere: `Answer by`, the binding note, expiry, and when Change meet time disappears
- [ ] The time picker's last slot is **end of {name}'s availability − 30 min** (22:00 → 21:30), and the copy shows it as `{latest}`
- [ ] `change_allowed` is false from meet − 0:45 and when no later slot fits; Date 01's pill, Date 02's chip and guide, and Date 07's sheet follow it without any client change
- [ ] **Keep the original** appears only on {name}'s open suggestion card in the chat — never on the Date screen's request card
- [ ] After Keep the original: the original stays, the card reads `You kept the original` / `{name} kept the original`, and **both** see their line (`You kept 19:00.` / `{name} kept 19:00.`)
- [ ] After Keep the original, the request card on the Date screen and the requester's waiting line are gone
- [ ] A kept or replaced suggestion never expires; an expired one posts `No answer by {deadline} — {time} stays.`
- [ ] A request still open at meet − 1:30 is the first card in the chat, followed by the `Messaging opened at …` line
- [ ] No "no-show" sentence appears anywhere in this story
- [ ] An agreed later time moves the chat unlock, the I'm here window, the Call it off deadline, End date's `From`, the + 2 h close and the next deadline
- [ ] There is no limit on agreed changes; each new suggestion still needs a fitting slot and meets the deadline
- [ ] Launch clean-up: a date with an open place suggestion shows `No longer possible` and the line; a date without one shows nothing
- [ ] On 375 × 667, after Keep the original the new line is visible without scrolling (the thread jumps to the newest item)
- [ ] Copy matches the strings above exactly
- [ ] **Evidence of done:** screenshots of **A–E and G** at **375 × 667, 390 × 844 and 430 × 932**, plus F and H at 390 × 844. One recording on two phones: suggest 19:30 → Keep the original → both see their line, 19:00 stays.

## Tracking

Taxonomy **1.4.44 → 1.4.45** (in the attachment, `tracking/events.json`). Registry stays **1.4.53** (no value set changes). `event_count` **308 → 309**.

| What | Event | Change |
|---|---|---|
| Keep the original accepted | `change_kept` | **NEW, server** · `date_id`, `suggestion_id`, `kind`, `seconds_since_suggested`, `minutes_to_deadline` |
| Picker shown / closed | `change_picker_opened` · `change_picker_dismissed` | `kind` is `time` only |
| Suggestion stored | `change_suggested` | `kind` `time` only · **`from_search` REMOVED** · `minutes_to_deadline` until meet − 0:45 |
| I agree accepted | `change_agreed` | `kind` `time` only · `minutes_to_deadline` before meet − 0:45 |
| Expired | `change_expired` | fires at meet − 0:45; never for kept or replaced |

**Rules**
- `change_kept` fires on the accepted write only. A rejected tap (race) fires nothing.
- **The launch clean-up fires no event.**
- §42 `change_entry` is unchanged; `cancel_sheet` stays the Cancel my date entry.
- **Must NOT fire:** any change event with `kind: "place"`; `message_sent` / `message_received` for a suggestion or a kept line.

**Tracking acceptance criteria**
- [ ] One `change_suggested` per stored suggestion and at most one of `change_agreed`, `change_kept` or `change_expired` per suggestion
- [ ] No change event carries `kind: "place"` or `from_search`

## Out of scope

When a match can happen and its meet time — the 1 h buffer and "the 30-minute date must fit" at match time go into the **Matching 01 update** (next ticket). Moving a date to another day. Push copy (notifications pass).

## Dependencies

- **Before:** Date 01 update and Date 02 update (built).
- **Reads from:** Check-In 02 (the match's availability, for the slot list).
- **Used by:** Date 07 (its sheet opens this picker and reads `change_allowed`).

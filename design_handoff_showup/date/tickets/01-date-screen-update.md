# [Date 01] Date screen — update for the proof rework

**Parent:** [Epic] 07a Match & date confirmation — proof rework (8 Dec 2026) · **Type:** Story · **Priority:** Highest — second in the epic's build order, after Date 03
**Updates:** [Date 01] Date screen — from the match until the date ends (17 Nov 2026), **as built**. Only what is named here changes; everything else stays exactly as built.
**Blocked by:** Date 03 (I'm here) — the footer and the after-I'm-here state read its state.
**Attachments:** `01-date-screen-update-spec-sheet.png` (frames A, B, G, J, H, I, D · callouts ①–⑩; violet = another story's UI)

📎 **Reference implementation:** `design_handoff_showup/date/screen-date-reference.jsx` — the code that renders the attached spec sheet. Read values from it rather than measuring the PNG. Load `screen-imhere-reference.jsx` (Date 03) first.
Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css` · Rules: **`design_handoff_showup/showup-proof-rules.md` §3, §4, §6**
**Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing · on whether a date counts or is confirmed, `showup-proof-rules.md` wins over everything.

## Description

The Date screen stays the home of an active date. The proof rework changes five things on it:

1. **The footer** is now Date 03's: the **I'm here bar** until your own I'm here, then the **date status bar**. The old Check-in bar and its End date link are gone.
2. **The place never changes.** The locked Coordinate card has **one** button, **Change meet time**. Change location is gone, and "Meeting place" becomes **Your meeting point**.
3. **The red link is Cancel my date**, with a new visibility: until your own I'm here, and **gone for good** once you suggested another time or sent "I can't make it today".
4. **The show-up pill** replaces "N dates attended": `●●●●○ 4/5 ⓘ` (built in Search 01).
5. **"How the date works"** gets new copy for rows 1, 2 and 4.

The chat no longer opens early on a check-in — that rule (16 Nov) is retired.

**Seven frames** (sample date 19:00 → chat opens 17:30, I'm here window 18:50–19:30; real values from the date payload):

| | Frame | When | Kit props (`ScreenMatchCoord`) |
|---|---|---|---|
| A | Locked — one Change meet time | before meet − 1:30 | `coordOpen={false} checkInFlow` |
| B | Available — I'm here bar | chat open, no I'm here yet | `coordOpen checkInFlow hereWindow="open"` |
| G | After your I'm here | your own I'm here stored | `coordOpen hereState="you" hereWindow="open"` |
| J | Call-off request received | {name} asked to call it off | `coordOpen checkInFlow coordUnread={{ calloff: true, time: '17:39', deadline: '19:00' }}` |
| H | You suggested another time | before the chat opens, your suggestion pending | `checkInFlow earlyChange tall change={{ kind: 'time', value: '19:30', was: '19:00', status: 'pending', by: 'you' }}` |
| I | You can't make it today | you sent "I can't make it today" | `coordOpen checkInFlow tall cancelGone="calloff"` |
| D | Full scroll | locked, the whole column | `coordOpen={false} tall checkInFlow` |

## Decided before build (27 Nov – 8 Dec 2026)

- **No place change** (rule 3). Only the time can change, until meet − 0:45, inside the other person's availability. Not agreed → the original time stays binding.
- **One Change meet time pill** on the locked card, full width — not two tiles.
- **The chat opens only at meet − 1:30.** I'm here opens at meet − 10, so it can never open the chat early.
- **Cancel my date** (renamed from "Cancel this date") — from the match until your own I'm here. Being confirmed by {name} counts as your own I'm here.
- **The link is gone for good** once **you** suggested another time — from this screen, the chat or the cancel sheet; agreed, declined or unanswered — or sent **"I can't make it today"** in the chat. It never comes back, even if {name} agrees to your time. A plain chat message ("running late") does not remove it.
- **No pronouns in copy.** `{name}` is repeated; names are always the live value, never hard-coded.
- **"How the date works":** row 1 says `Halfway between you.`; row 4 says `Tap End date when your date is over.`

## Retire — remove from the build

- The **Change location** tile, and the line `Request to change the location or meet time.`
- The **Check-in bar**, its **End date** link, and the `checkedIn` footer swap.
- The **early chat unlock on a check-in** (16 Nov) and `coordinate_unlocked` cause `arrival_check_in`.
- **"N dates attended"** on the intent card and in About.
- **Cancel this date** and its **penalty-guard** sheet entry. The link now opens Date 07's Cancel my date sheet.
- The old "How the date works" copy (`Check in when you arrive` …).

## Layout — read this before building

- Nothing moves. One scroll → sticky footer → TabBar, as built. Only the footer's **content** changes (③).
- **Change meet time pill (①):** full width inside the locked card, under the line `Request to change the meet time.` — kit `Button` soft with a violet hairline and the clock icon. Values in `CoordinateModule`.
- **Quiet line (⑧):** sits exactly where the red link was, at the end of the scroll — 12.5 / 1.5, subtle, centred, max-width 320, padding 10 / 28 / 0.
- **Call-off slot (⑨):** the hoisted Coordinate slot (state C, above the time + place card), the same slot a new message uses.
- Never hard-code Y positions — the footer is sticky in the column.

## What is not ours

- **Footer content** — `ImHereBar`, `DateStatusBar` and every I'm here sheet: **Date 03** (built before this story).
- **Show-up pill and its info sheet** — `ShowUpCount` (count / of / New / ⓘ) and `ShowUpInfoSheet`: **Search 01**. Until it ships, render `ShowUpCount` as built.
- **Change meet time picker** and the change tags / binding note: **Date 05**.
- **Cancel my date sheet** and its outcome: **Date 07**.
- **Call-off card** content and logic: **Date 11**. This story renders the slot.
- **Report a problem / End date:** **Date 06**.

## Copy — final strings

`{name}` is the match's first name. `{meet − n}` is computed from the latest **agreed** meet time.

**Time + place (⑤):** `Meeting time:` · **`Your meeting point:`** (was `Meeting place:`)
**Coordinate, locked (A):** `Coordinate with {name}` · `Sort last-minute details before you meet` · `Messaging available from {meet − 1:30}` (tomorrow: `Messaging available tomorrow from {meet − 1:30}`) · line **`Request to change the meet time.`** · pill **`Change meet time`**
**How the date works (⑥):**
- `Meet at {place} at {time}` / **`Halfway between you.`**
- **`Tap I'm here at the meeting point`** / **`From {meet − 10} to {meet + 30}.`**
- `30 minutes, no pressure` / `Stay if you're vibing, leave with a smile.` (unchanged)
- **`End the date in the app when you're done`** / **`Tap End date when your date is over.`**

**Link (⑦):** **`Cancel my date`**
**Quiet line — you suggested another time (H):** `You suggested another time. If you can't make it after all, call it off together in the chat.` — before the chat opens: `… call it off together in the chat once it opens at {meet − 1:30}.`
**Quiet line — you can't make it today (I):** `You told {name} you can't make it today. To end the date, call it off together in the chat.`

All other strings stay as built. Product terms capitalise exactly: **Show Up · Show-up Rate · Match Mate · Check-In**.

## Behaviour

**Footer (③).** `here.state === 'none'` → `ImHereBar`; otherwise → `DateStatusBar`. Both come from Date 03 with their own states (before / open / closed; status / confirmed). The swap happens in place, without a layout jump.

**Change meet time (①, ②).** Opens the Date 05 time picker. Shown on the locked card (A) only, and only while all three hold:
- it is before **meet − 0:45**;
- **neither** person has tapped I'm here;
- a later slot exists inside {name}'s availability (Date 05 decides).
In B and C the pill is not shown — the chat's chip does the job. If the pill is hidden on A, the line above it is hidden too.

**Time states.** A → B in place at **meet − 1:30** of the latest agreed time — no reload, no toast — and only then. B → C when an unread message or a call-off request arrives; C → B once read or answered.

**Call-off request (⑨, J).** When {name} sends "I can't make it today" and asks to call it off (Date 11), the hoisted slot shows Date 11's card. This story only puts it in the slot (`coordUnread.calloff`).

**Cancel my date (⑦).** Opens Date 07's sheet. Shown from the match until **your own I'm here** (G has no link). Hidden **for good** (⑧) once:
- **you** suggested another time — from this screen, the chat or the cancel sheet — whatever the answer; or
- **you** sent "I can't make it today" in the chat.
In its place, the matching quiet line (H or I). The state comes from the server, so it survives reinstall and a second device. A suggestion from **{name}** does not hide your link.

**Show-up pill (④).** The intent card and About render `ShowUpCount` with the other person's count and total (`4/5`), or `New` with no dates. Tap ⓘ → `ShowUpInfoSheet`. Both are Search 01's.

**Leaving.** The screen is left only by the 07a endings: End date / Report (06) · Cancel my date (07) · the other side's outcome (08) · + 2 h (09) · called off together (11) · account gone (12).

**Reopen / offline.** Every state is read from the server on open: footer, pill visibility, link or quiet line.

## Build inventory

- **Client:** `CoordinateModule` locked branch with the one pill; the footer switch on `here.state`; `DateWorksCard` copy; the link / quiet-line switch; the call-off slot in the hoisted position; `ShowUpCount` on the intent card and in About.
- **Server:** in the date payload — `cancel_link_gone` (bool, with its cause `suggested_time | cant_make_it`), `change_allowed` (pill visibility: before meet − 0:45, no I'm here yet, a later slot exists), the viewer's I'm here state (Date 03), the call-off request (Date 11), show-up count and total for the other person.
- **Remove:** the second tile, the Check-in bar and its swap, the early unlock, "N dates attended", the penalty-guard entry.

## Acceptance criteria

- [ ] **A:** the locked card shows `Request to change the meet time.` and **one** full-width `Change meet time` pill; there is **no Change location** anywhere on the screen
- [ ] The pill opens the Date 05 time picker; it is not rendered after meet − 0:45, after either person's I'm here, or when no later slot exists — and the line above it goes with it
- [ ] The time + place card reads `Your meeting point:`
- [ ] **A → B happens only at meet − 1:30**; an I'm here never opens the chat early (there is no `arrival_check_in` path)
- [ ] **B:** the footer is Date 03's I'm here bar; there is **no End date link** under it
- [ ] **G:** after your own I'm here (or being confirmed by {name}) the footer is the date status bar and **Cancel my date is not rendered**
- [ ] **J:** a call-off request shows in the hoisted Coordinate slot above the time + place card
- [ ] `Cancel my date` (13 / 600, danger) opens Date 07's sheet — not the old penalty guard
- [ ] **H:** after **you** suggested a time, the link is replaced by the quiet line, with `once it opens at {meet − 1:30}` before the chat opens; it does **not** return when {name} agrees, declines or lets it expire
- [ ] **I:** after **you** sent "I can't make it today", the link is replaced by its quiet line, for good
- [ ] A suggestion from {name}, or a plain chat message, leaves your link in place
- [ ] Link / quiet-line state is the same after app restart and on a second device
- [ ] The intent card and About show `ShowUpCount` (`●●●●○ 4/5 ⓘ`, or `New ⓘ`); `dates attended` appears nowhere
- [ ] "How the date works" shows the four rows exactly as under *Copy*
- [ ] No pronoun appears in any new string; `{name}` is always the live value
- [ ] Everything not named in this ticket is unchanged from the 17 Nov build
- [ ] **Evidence of done:** screenshots of **A, B, G, J, H, I** at **390 × 844**, and **D** as a full-page capture at **375 × 667, 390 × 844 and 430 × 932** — nine images. Plus one screen recording: suggest a time from A, see the quiet line, have the other account agree, confirm the link stays gone.

## Tracking

Taxonomy **1.4.38 → 1.4.39** · registry **1.4.44 → 1.4.45** (both in the attachment, `tracking/`). No new events; `event_count` stays 305.

**Value changes — read these:**
- `coordinate_unlocked.cause` — value **`arrival_check_in` RETIRED**. Only `time` remains. ⚠ An emitter written for 16 Nov still compiles — remove that branch.
- `date_screen_viewed.checked_in` — **same name, new source:** the viewer's own I'm here (their `arrival_confirmed` exists, including being confirmed by {name}).
- `action_chip_used` with `surface coordinate_card` — now only `reason change_time` (the Change location tile is gone).
- enums §42 `change_entry` — `coordinate_tile` now means the one Change meet time pill. Values unchanged.

**Unchanged and still fired here:** `date_screen_viewed` (once per visit) · `date_quick_action_tapped` · `coordinate_unlocked` (server). The pill's info sheet, the link's sheet and the call-off card fire their own stories' events.

**Tracking acceptance criteria**
- [ ] No `coordinate_unlocked` with `cause arrival_check_in` is sent in any flow
- [ ] `date_screen_viewed.checked_in` is true after your own I'm here and after being confirmed by {name}, false before
- [ ] The Change meet time pill sends `action_chip_used` `reason change_time, surface coordinate_card`; nothing sends `change_place` from this screen

## Out of scope

Notifications (later pass) · Instant Mode · the Match Mate content (Date 10) · the review (flow 10) · Order Ride.

## Dependencies

- **Before:** Date 03 (footer, I'm here state).
- **Slots for:** Date 05 (picker), Date 07 (sheet), Date 11 (call-off card), Search 01 (`ShowUpCount`, `ShowUpInfoSheet`). A slot whose story has not shipped stays as built or renders nothing — no placeholder.

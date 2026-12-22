# [Date 07] Cancel my date — the sheet, the message and what both people see

**Parent:** [Epic] 07a Match & date confirmation — proof rework (8 Dec 2026) · **Type:** Story · **Priority:** Highest — with 06 and 11 in the epic's build order
**Replaces:** [Date 07] Cancel this date (17 Nov 2026) and Review 04's reach-out variants — **retired**. The penalty logic is removed, not adapted (see *Retire*).
**Blocked by:** Date 01 update (the red link and its visibility) · Date 03 (I'm here state — it hides the link and decides the other person's ✓)
**Blocks:** Date 11 (its "Cancel my date" on the call-off card and the expired request use this story's endpoint and outcome screens) · Date 08, 09, 11, 12 (reuse `ProofOutcome`)
**Attachments:** `07-cancel-my-date-spec-sheet.png` (frames A–H · callouts ①–⑫; violet = another story's UI, red = failure state)

📎 **Reference implementation:** `design_handoff_showup/date/screen-cancel-my-date-reference.jsx` — the code that renders the attached spec sheet. Read values from it rather than measuring the PNG. Load `screen-imhere-reference.jsx` (Date 03) and `screen-end-report-reference.jsx` (Date 06) first.
Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css` · Rules: **`design_handoff_showup/showup-proof-rules.md` §7–§8**
**Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing · on whether a date counts or is confirmed, `showup-proof-rules.md` wins over everything.

## Description

The red **Cancel my date** link on the Date screen (built in Date 01) opens a sheet that tries to save the date first — a later time, or a message to {name} once the chat is open. If the person still cancels, they must **tell {name} why** (20–300 characters). Then:

- **The canceller:** the date counts as **1 of the last 5, not confirmed**. No review. Search opens again.
- **{name}:** sees **"{name} had to cancel"** with the message. The date **doesn't count** — or counts as **confirmed** if {name} had already tapped I'm here (*a fact stands*). No review. Search opens again.
- **Both:** never see each other in Search again.

There are **no penalty points** any more, and no reach-out exception — talking first leads to *Call it off together* (Date 11), which counts for neither.

**Eight frames, one ticket** (sample date 19:00; real values from the date payload):

| | Frame | When | Kit props |
|---|---|---|---|
| A | Sheet — chat not open yet | link tapped before meet − 1:30 | `<ScreenCancelConfirm/>` |
| B | Message written | 20+ characters typed | `<ScreenCancelConfirm initialNote="…"/>` |
| C | Sheet — chat open | link tapped from meet − 1:30 | `<ScreenCancelConfirm chatOpen/>` |
| D | From meet − 0:45 | a time change is no longer possible | `<ScreenCancelConfirm changeClosed/>` |
| E | Cancel didn't go through | the cancel request failed | `<ScreenCancelConfirm chatOpen error/>` |
| F | You cancelled | the canceller, after success | `<ScreenCancelledAlone/>` |
| G | What {name} sees | {name} hadn't tapped I'm here | `<ScreenPartnerCancelledAlone/>` |
| H | …if {name} had tapped I'm here | {name}'s ✓ stands | `<ScreenPartnerCancelledAlone confirmed/>` |

`ScreenCancelConfirm` is the canvas host (a blurred screen behind the sheet); build the sheet over the real Date screen.

## Decided before build (29 Nov – 10 Dec 2026)

- **Renamed** "Cancel this date" → **Cancel my date** (8 Dec). Buttons **Keep my date** / **Cancel my date**.
- **No penalty points, no cost box with a number, no review for the canceller.** It counts as 1 date, not confirmed.
- **A message is required:** `Tell {name} why`, **at least 20 characters (trimmed), at most 300** (10 Dec). Cancel my date stays disabled below 20; input stops at 300.
- **{name} sees the message** on "{name} had to cancel". The date doesn't count for {name} — unless {name} had tapped I'm here: then it counts as confirmed.
- **Never matched again** — both directions, permanent, server-enforced (kept from 16 Nov).
- **Change meet time on the sheet** opens Date 05's time picker. **A sent time closes the sheet** and returns to the Date screen with the suggestion shown — and the Cancel my date link is **gone for good** (8 Dec). No in-sheet "requested" state.
- **Message {name}** shows only while the chat is open (from meet − 1:30): talking first can lead to Call it off together (Date 11).
- **Change meet time follows the time-change rule:** shown before meet − 0:45, while neither person has tapped I'm here, and when a later slot exists. One check, shared with Date 01 and Date 05 — not a copy.
- **No pronouns in copy** (10 Dec): "her evening", "her side", "She chose…", "she learns…", "shown her…" are reworded with `{name}`.

## Retire — remove from the build

- The **penalty guard**: the cost box with "Show-up Rate by 10", `penalty_points`, the rate-config value in copy, `reached_out` and the reach-out exception (Review 04).
- **Change location** on the sheet, and the in-sheet "requested · waiting for {name}" state.
- The canceller's landing on flow 10 **`rating-you-noshow`** / **`you_cancelled_reached_out`** — replaced by F, no review.
- **Don't cancel my date / Cancel anyway / Message {name} instead** → Keep my date / Cancel my date / Message {name}.
- The old **`ScreenPartnerCancelled`** default variant ("Find someone who shows up") → G / H.
- The **0:30** cutoff → **0:45**.
- Events, payload fields and values listed under *Tracking*.

## Layout — read this before building

- **A–E are one `ModalShell` bottom sheet** over the Date screen. Height from content; it scrolls inside on every device, so the buttons are reached by scrolling. States change parts of the sheet in place — never a second sheet.
- **Date 05's time picker opens over the sheet.** Closing it returns to the sheet with everything kept (the typed message too). Sending closes the picker **and** the sheet.
- **The error box (⑩)** sits above the buttons. Buttons keep their order, size and label.
- **F–H are full screens** built on `ProofOutcome` (built here, reused by 06, 08, 09, 11, 12): hero card → optional quote → rows → flex spacer → one CTA. Never absolute Y.
- On the sheet frames the phone is drawn taller than 844 so the whole sheet is visible.

## What is not ours

- **The red link** on the Date screen and its visibility (until your own I'm here; gone for good after you suggested a time or sent "I can't make it today") — **Date 01**.
- **The time picker** and the suggestion it posts — **Date 05**.
- **The chat** — **Date 02**. **Call it off together** — **Date 11** (it calls this story's endpoint for its own Cancel my date and the expired request).
- **Push copy** for "{name} had to cancel" — notifications pass.

## Copy — final strings

`{name}` is the match's first name. `{day}`, `{meet}`, `{place}` are the latest **agreed** values.

**Header (①):** pill `{day} · {meet} · {place}` (e.g. `Tonight · 19:00 · Cafe Krone`) · `{name} is counting on you.`
**Title + body (②):** `Cancel your date?` · `{name} cleared the evening and is looking forward to meeting you. Cancelling lands on {name}'s side of the screen.`
**Reasons (③):** `Almost every date leaves you glad you went. The hard part is only the front door.` · `{name} chose you out of everyone. That's rare — showing up honours it.` · `You'll go to sleep proud you stayed real and kept your word.`
**Solution box (④ ⑤):** `Sometimes life happens — find a solution with {name}!` · `Would a later time work? Request it — if {name} agrees, your date goes ahead.` · tile `Change meet time` · while the chat is open: `Talk to {name} first — if you both agree, it won't count for either of you.` · button `Message {name}`
**What it counts (⑥):** `Counts as one of your last 5 dates, not confirmed.`
**Message (⑦):** `Tell {name} why` · `Required, at least 20 characters. {name} sees this message with your cancellation.` · placeholder `Explain why and say sorry to {name}…` · counter `{n}/300`
**Buttons (⑧ ⑨):** `Keep my date` · `Cancel my date` · `This can't be undone — your date is off and you and {name} won't see each other in Search again.`
**E · Failed (⑩):** `Couldn't cancel the date. Check your connection and try again.`
**F · You cancelled (⑪):** `Date cancelled` · `We've let {name} know and shown {name} your message.` · rows `Counts as 1 of your last 5 dates, not confirmed.` · `You and {name} won't see each other in Search again.` · `Search is open again.` · CTA `Find your next date`
**G / H · {name} had to cancel (⑫):** `{name} had to cancel` · G body `You made room in your day and were ready to show up.` · H body `You were already at the meeting point.` · quote label `{name}'s message` · `“{message}”` · G row `This date doesn't count for you.` · H row `Your I'm here stays — this date counts as confirmed for you.` · rows `You and {name} won't see each other in Search again.` · `Search is open again.` · CTA `Find your next date`

## Behaviour

**Opening**
- The red link (Date 01) opens the sheet. Shown only while the link is (until your own I'm here; never after you suggested a time or sent "I can't make it today").
- `Keep my date`, the scrim or a swipe-down closes it. **Nothing is stored** — the typed message is discarded.

**Change meet time (④)**
- Shown while a time change is possible (before meet − 0:45, neither person has tapped I'm here, a later slot exists in {name}'s availability). Re-evaluate when the sheet opens and when the clock passes meet − 0:45 while it's open (→ D).
- Opens Date 05's time picker over the sheet (`entry cancel_sheet`). Closing the picker without sending returns to the sheet unchanged.
- **Sending** posts the suggestion exactly as Date 05 does, closes the picker **and** the sheet, and lands on the Date screen showing the pending suggestion. The link is gone for good (Date 01's quiet line). Nothing is cancelled.

**Message {name} (⑤)** — only while the chat is open. Closes the sheet and opens the chat (Date 02). Nothing is cancelled.

**The message (⑦)**
- Plain text, one field. The counter shows `{n}/300`, in danger colour from 280; input stops at 300 characters (pasting more is cut at 300).
- **Cancel my date** is enabled only when the trimmed text has **20 or more** characters. Whitespace doesn't count.
- The text survives opening and closing the picker and a failed cancel; it is discarded when the sheet closes without a cancel.

**Cancel my date (⑨)**
- Sends the cancel with the message. Both buttons are inert while it runs. **The date is not cancelled until the server confirms.**
- **The server refuses** — whatever the client sends — when: the date isn't active · the canceller has their own I'm here or was confirmed · the canceller suggested a time or sent "I can't make it today" (the link is gone for good) · the trimmed message is under 20 or over 300 characters.
- **On success, in one transaction:** the date is **cancelled for both** · the canceller's record gets **1 date, not confirmed** · {name}'s record: **no date**, or **confirmed** if {name} had their own I'm here · the **permanent pair block** in both directions · open suggestions and call-off requests for the date close · the chat closes · the + 2 h close (Date 09) no longer applies · the message is stored with the date and {name} is notified (push copy: notifications pass).
- **The canceller → F.** Search, Likes and Instant open at once.
- **{name} → G or H** on the next open (or from the push). Search, Likes and Instant open at once. One screen, no back.
- **Both cancel at the same moment:** the first to reach the server wins; the second request returns *already cancelled* and that person lands on G / H.
- **Something changed meanwhile** (the canceller tapped I'm here on another device, or the date ended): the server refuses; the sheet closes and the Date screen refreshes.

**E · Failed** — the sheet stays, `EndErrorBox` with the cancel text appears above the buttons, the message is kept, `Cancel my date` retries. `Keep my date` still works.

**F / G / H** — `Find your next date` → Search. The Date screen is gone for both.

## Data stored

- **On cancel:** cancelled state, who cancelled, `entry`, timestamp, `hours_notice` (to the latest agreed meet time), both people's I'm here at that moment, and the **message** (shown to {name} on G / H; kept with the date record; never sent to analytics).
- **Pair block:** both user IDs, the date ID, timestamp, reason `cancel_my_date`. Permanent; read by the Search filter (`matching-plan.md` rule 7).
- Nothing is stored on open, Keep my date, scrim, Message {name}, or a picker closed without sending.

## Build inventory

- **Client:** `CancelDateConfirmSheet` (states A–E, the 20–300 rule and counter); wiring Change meet time to Date 05's picker with `entry cancel_sheet` and the close-on-send; `EndErrorBox` with the cancel text (Date 06's box, `text` prop); `ProofOutcome` + `proofRow` (built once here); `ScreenCancelledAlone` (F); `ScreenPartnerCancelledAlone` (G / H).
- **Server:** the cancel endpoint (validations above, serialised per date, `entry` so Date 11 can call it), the cancelled state for both, both records, the pair block and its Search filter, closing open suggestions / call-off requests and the chat, cancelling the + 2 h job, storing and serving the message, the push trigger.
- **Remove:** everything under *Retire*.

## Acceptance criteria

- [ ] The red link opens the sheet; Keep my date, scrim and swipe-down close it and store nothing
- [ ] There is **no** penalty number, cost box with points, Change location or review anywhere in this flow
- [ ] Change meet time shows only while a time change is possible; from meet − 0:45 (or after either I'm here, or with no later slot) it's gone and D shows
- [ ] Sending a time from the sheet closes the sheet, the Date screen shows the suggestion, and the Cancel my date link never comes back
- [ ] Message {name} shows only while the chat is open, opens the chat and cancels nothing
- [ ] Cancel my date is disabled until the trimmed message has 20 characters; 19 characters plus spaces stays disabled; the field stops at 300; the counter turns danger colour from 280
- [ ] The cancel happens only after the server confirms; a failure shows E, keeps the message, and the button retries
- [ ] The server refuses a cancel from someone with their own I'm here, after the link is gone for good, or with a message outside 20–300 — whatever the client sends
- [ ] On success the canceller sees F and can search at once; {name} sees G (or H if {name} had tapped I'm here) with the exact message, and can search at once
- [ ] The canceller's record shows 1 date, not confirmed; {name}'s shows nothing for G and a confirmed date for H
- [ ] After a cancel the two never appear in each other's Search, Likes or Instant (both directions, Freemium and Premium)
- [ ] Two simultaneous cancels end in one cancelled date; the second person lands on G / H
- [ ] No pronoun in any string; copy matches the strings above exactly
- [ ] **Evidence of done:** screenshots of **A–H** at **375 × 667, 390 × 844 and 430 × 932** — 24 images (on 375 × 667, state that the buttons are reached by scrolling the sheet). Plus two recordings on two phones: (1) link → message → Cancel my date → canceller on F, the other phone on G with the message → both search: neither appears; (2) link → Change meet time → send → back on the Date screen with the suggestion and no link.

## Tracking

Taxonomy **1.4.40 → 1.4.41** · registry **1.4.46 → 1.4.47** (both in the attachment, `tracking/`). No new events; `event_count` stays 305.

| What | Event | Payload |
|---|---|---|
| Sheet shown | `cancel_guard_shown` | **respecified** · `date_id`, `chat_open`, **`change_allowed` NEW**, `minutes_before_start` · `penalty_points` **REMOVED** |
| Sheet closed without a cancel | `cancel_abandoned_at_guard` | **respecified** · `date_id`, `exit` (§46: `keep` · `dismissed` · `message` · **`change_sent` NEW**) · `change_requested` **REMOVED** |
| Picker from the sheet | `change_picker_opened` · `change_picker_dismissed` · `change_suggested` | Date 05's events · `entry`: `cancel_sheet` (§42, time only) |
| Date cancelled | `date_cancelled` | **respecified, server** · `date_id`, `hours_notice`, **`entry` (§55 NEW)**, **`note_chars` NEW**, **`partner_checked_in` NEW** · `penalty_points`, `reached_out`, `change_requested` **REMOVED** |
| F shown | `screen_viewed` | `screen_id: "date_cancelled_by_you"`, `screen_name: "Date - Cancelled by you"` (§11 — **NEW row**) |
| G / H shown | `screen_viewed` | `screen_id: "date_partner_cancelled"` (§11 — **respecified**: had to cancel + message, two variants) |

**Value changes — read these:**
- ⚠ `date_cancelled` lost `penalty_points`, `reached_out` and `change_requested`. An emitter written for 16 / 25 Nov still compiles — remove those fields.
- §46 gains **`change_sent`**: a time sent from the sheet closes it, so it is an exit.
- §55 **`cancel_entry`** is NEW: `cancel_link` (this story) · `calloff_card` · `calloff_expired` (Date 11).

**Rules for this story**
- `cancel_guard_shown` fires each time the sheet opens. There is no separate link-tap event.
- `cancel_abandoned_at_guard` fires once when the sheet closes without a cancel. Opening the picker, or closing it without sending, is not an exit.
- **`date_cancelled` fires once, on server success only.** A failed cancel fires nothing; a retry that succeeds fires it once; the losing one of two simultaneous cancels fires nothing.
- `note_chars` is the trimmed length. **The message text is never sent** — not in any event.
- `Find your next date` fires nothing — Search's `screen_viewed` with `referrer_screen_id` measures it.
- **Must not fire from this story:** `date_ended` (Date 06) · `calloff_*` (Date 11) · any flow 10 review event · `cancel_link_tapped`, `partner_cancellation_received`, `rematch_started` (retired 16 Nov).
- **Never in a payload:** coordinates, place, free text, {name}'s user ID.

**Tracking acceptance criteria**
- [ ] `cancel_guard_shown` carries `change_allowed` and no `penalty_points`
- [ ] A time sent from the sheet fires `change_suggested` (`entry cancel_sheet`) and `cancel_abandoned_at_guard` with `exit change_sent`
- [ ] `date_cancelled` fires exactly once per cancelled date with `entry cancel_link`, `note_chars` 20–300 and `partner_checked_in`, and never with the removed fields
- [ ] F fires `screen_viewed` `date_cancelled_by_you`; G / H fire `date_partner_cancelled`

## Out of scope

The red link and its visibility (Date 01) · the picker and its rules (Date 05) · the chat (Date 02) · Call it off together and its card (Date 11) · End date and Report (Date 06) · push copy (notifications pass) · Settings.

## Dependencies

- **Before:** Date 01 update (the link) · Date 03 (I'm here state) · Date 06 (`EndErrorBox`) · Date 05 (time picker — built; its update follows later, the `cancel_sheet` entry already exists).
- **After:** Date 11 calls the cancel endpoint (`calloff_card`, `calloff_expired`) and reuses F / G / H · Date 08, 09, 11, 12 reuse `ProofOutcome` · Matching reads the pair block.

# [Date 03] I'm here — proving you showed up, and confirming each other

**Parent:** [Epic] 07a Match & date confirmation — proof rework (8 Dec 2026) · **Type:** Story · **Priority:** Highest — first in the epic's build order
**Replaces:** [Date 03] Arrival check-in (17 Nov 2026) — **retired**. Remove its UI, its store logic and its events (see *Retire*).
**Blocks:** Date 01 update · Date 06 · Date 07 · Date 08 · Date 09 · Date 11 · Date 12 — they all read this story's state.
**Attachments:** `date-03-im-here-spec-sheet.png` (frames A–Q, callouts ①–⑯; violet = another story's UI)

📎 **Reference implementation:** `design_handoff_showup/date/screen-imhere-reference.jsx` — the code that renders the attached spec sheet. Read values from it rather than measuring the PNG.
Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css` · Rules: **`design_handoff_showup/showup-proof-rules.md` §4–§5**
**Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing · on whether a date counts or is confirmed, `showup-proof-rules.md` wins over everything.

## Description

The only way a date is confirmed is a fact at the meeting point. This story builds that fact: **I'm here**. A person taps I'm here at the meeting point; the phone's location proves it. When the location can't, the two people prove it to each other — one shows a code, the other scans it — or one confirms the other with **"{name} is here"**.

Everything that decides later whether a date counts reads the state built here: Date 06 (End date), 07 (Cancel my date), 08 (what the other side sees), 09 (closed at + 2 h), 11 (Call it off together), 12 (account gone).

**Seventeen frames, one ticket** (sample date 19:00 → window 18:50–19:30; real values from the date payload):

| | Frame | When | Kit props (`ScreenMatchCoord`) |
|---|---|---|---|
| A | I'm here bar | meet − 10 … + 30, not tapped | `coordOpen checkInFlow hereWindow="open"` |
| B | Before the window | before meet − 10 | `… hereWindow="before"` |
| C | Window closed | after + 30, not tapped | `… hereWindow="closed"` |
| D | Checking location | tap on I'm here | `… initialHerePopup="locating"` |
| E | No location fix | no fix | `… initialHerePopup="locerror"` |
| F | Not saved | location read, server not reached | `… initialHerePopup="saveerror"` |
| G | Too far | more than 50 m away | `… initialHerePopup="far"` |
| H | Your code — first to tap | after your own I'm here | `coordOpen hereState="you" hereWindow="open" initialHerePopup="qr"` |
| I | Show your code instead | from E or G | `coordOpen checkInFlow hereWindow="open" initialHerePopup="qr-pending"` |
| J | {name} is here — guard | from H, K or L | `coordOpen hereState="you" hereWindow="open" initialHerePopup="guard"` |
| K | After your I'm here | you tapped, {name} not confirmed | `coordOpen hereState="you" hereWindow="open"` |
| L | Let {name} scan your code | K → {name} is here | `… initialHerePopup="qr-arrived"` |
| M | {name} confirmed | scan or J done | `coordOpen hereState="both" metConfirmed hereWindow="open"` |
| N | What the other person sees | you tapped; {name} hasn't | `coordOpen checkInFlow hereWindow="open" coordUnread={{ arrival: true, time }}` |
| O | Scan {name}'s code | second person, or GPS failed | `coordOpen checkInFlow hereWindow="open" partnerHere initialHerePopup="scan"` |
| P | Scan failed | unreadable or wrong code | `… initialHerePopup="scanfail"` |
| Q | You're both here | after a scan, J, or both GPS taps | `coordOpen hereState="both" hereWindow="open" initialHerePopup="both"` |

## Decided before build (27 Nov – 8 Dec 2026)

- **I'm here replaces Check-in.** No guard sheet, **no undo**, no "You are amazing for showing up!", no "match told on Close". The other person is told **at once**. UI says **I'm here**; never "check-in" (that's the 48 h Check-In).
- **The window: meet − 10 to meet + 30**, from the latest **agreed** meet time. Before it the button reads `From {meet − 10}`; after it the bar offers only the scan. A time change moves the window.
- **50 m from the meeting point, checked on the server** (decided 8 Dec 2026, so the check can't be faked on the phone). The client sends the fix; the server decides. Too far → nothing stored, and **no distance is ever shown** (decided 6 Dec 2026).
- **When GPS can't prove it — the code.** "Show your code instead" (E, G) shows your code without confirming you; the other person's scan confirms **both**. Whoever taps first also gets the code (H), already confirmed, for the other to scan.
- **"{name} is here"** (J) confirms the other person — for a dead phone or no signal. Deliberate: a guard, Not yet first, no undo. It means they **met for a fact**.
- **Met for a fact** = a code scan, or J. Both tapping I'm here by GPS without a scan = each confirmed, **not** met for a fact (Date 06 then asks "Did you meet?"). This story stores the difference; 06, 08 and 09 use it.
- **Being confirmed counts as your own I'm here** (rule 7): after a scan or J, the person confirmed is treated exactly like one who tapped.
- **Scan and J stay possible after + 30** until the date ends.
- **The date status bar** (K) replaces the old End Date bar after your own I'm here: "Is {name} with you? Tap {name} is here." over **{name} is here · End date**. Once {name} is confirmed (M): End date only. End date itself is Date 06.
- **Both confirmed → one ice breaker each** (Q), a different one per person, from Date 10's list.
- **Pushes** at meet − 10 ("You can tap I'm here") and meet + 5 ("Are you there? Tap I'm here") fire from the server; their copy is written in the notifications pass. Build the triggers, use temporary copy.
- **No pronouns in copy** (8 Dec 2026): `{name}` is repeated — "Yes, {name} is here", "Scan {name}'s code".

## Retire — remove from the build

From [Date 03] Arrival check-in: `CheckInBar` · `CheckInConfirmSheet` (guard, `note`, `locError`) · `CheckInDoneSheet` (and **Undo check-in**) · `useArrivedGate` · the "{name} has arrived" variant of the Coordinate card · the arrival check-in store's create / delete / commit-on-Close logic · events `arrival_confirm_shown`, `arrival_undone` (see *Tracking*). The `End date` link under the old Check-in bar goes too — End date needs your own I'm here.

## Layout — read this before building

⚠ **One column, one sticky footer.** The Date screen (Date 01): StatusBar → one scroll container → sticky footer (**`ImHereBar` ① until your own I'm here, then `DateStatusBar` ⑩**) → TabBar. The footer swaps on `here.state !== 'none'`; it is never positioned by Y.

⚠ **Every sheet is one `ModalShell`**, bottom sheet, height from content: D, E, F, G, H, I, J, L, Q. **The scanner (O, P) is full screen** over the Date screen.

- The other person's card (N) takes the hoisted unread slot of `CoordinateModule` (Date 01) — the same slot and treatment as a new message.
- The bar's copy wraps; at the largest text size the footer grows and the scroll above absorbs it. **K's two buttons stack under the text** — they don't fit one row at 390.

## What is not ours

- **The OS location prompt and settings.** Location off = the location gate (Search 04 / Profile 12, `context="date"`) blocks the whole Date screen, so I'm here can never be tapped without location. Consumed, not rebuilt.
- **The camera.** The scanner uses the platform camera and a standard QR reader library; the viewfinder frame and copy are ours.
- **The code's content.** The kit draws a placeholder pattern (`ImHereCode`). The real code is a **signed token from the server**, per date and person, valid only for this date.
- **Push delivery and copy** — notifications pass.
- **Status bar and home indicator** are mocks. Anchor to the safe-area insets.

## Copy — final strings

**A–C · I'm here bar:** `Your date with {name}` · `Tap at your meeting point — from {meet − 10} to {meet + 30}.` · button `I'm here` · before: `From {meet − 10}` (disabled) · closed: `The I'm here window has closed. If {name} is with you, scan {name}'s code.` · button `Scan {name}'s code`

**D · Checking:** `Checking your location…` · `Stay at your meeting point, {place}. This takes a few seconds.` · `Cancel`

**E · No fix:** `We couldn't find your location` · `Check your signal, then try again.` · `Try again` · `Show your code instead` · `Not now`
**F · Not saved:** `Couldn't save your I'm here` · `Check your connection and try again.` · `Try again` · `Not now`
**G · Too far:** `You're too far away from the meeting point` · `Move closer to {place} and try again.` · `Try again` · `Show your code instead` · `Not now`

**H · Your code (first):** eyebrow `Confirmed` · `You're here` · `We've let {name} know. When {name} arrives, let {name} scan this.` · `Only works for this date, tonight.` · `Done` · link `Confirm {name} is here instead`
**I · Fallback:** `Show {name} your code` · `Your location couldn't confirm you. When {name} scans this, you're both confirmed.` · `Only works for this date, tonight.` · `Done`
**L · From the bar:** `Let {name} scan your code` · `When {name} scans this, you're both confirmed.` · `Only works for this date, tonight.` · `Done` · link `Confirm {name} is here instead`

**J · Guard:** `Confirm {name} is here?` · `This confirms {name} came. It can't be undone.` · `Not yet` · `Yes, {name} is here`

**K · Date status bar:** `Your date with {name}` · `Is {name} with you? Tap {name} is here.` · `{name} is here` · `End date`
**M · Confirmed:** `Your date with {name}` · `Tap End date when your date is finished.` · `End date`

**N · The other person's card:** pill `Is here` · `{name}` · `is here · {time}` · `{name} is here at your meeting point.` · `I'm here` · `Scan {name}'s code` · `Open chat`

**O / P · Scanner:** `Scan {name}'s code` · `Point your camera at the code on {name}'s phone.` · error `That code didn't work. Make sure it's {name}'s code for tonight, then try again.` · `Try again`

**Q · Both here:** `You're both here` · `Enjoy your date with {name}.` · eyebrow `Your ice breaker` · {question} · `{name} gets a different one.` · `Let's go`

**Report entry (built here, wired by Date 06):** `Tap I'm here first.` · `So we know you made it to the meeting point.` (outside the window: `I'm here opens at {meet − 10}.`) · `I'm here` · `Not now`

Product terms: **I'm here** · **Show Up** · **Show-up Rate** · **Match Mate**. Typographic apostrophes.

## Behaviour

**Entry points — one action (`useImHere().tap`), four entries** (`entry`, enums §41): the bar (`date_screen`) · I'm here on the other person's card (`coordinate_card`) · the chat's I arrived chip (`chat_chip`, Date 02 wires it) · Report → "Tap I'm here first" (`report`, Date 06 wires it).

**Tap → D.** The client reads the location and sends it. The server checks: date active · inside the window · within 50 m of the meeting point · not already confirmed. Then:
- **Stored** → H for this person (already confirmed), and the other person's Coordinate card shows N **at once** (realtime + push).
- **No fix** → E · **too far** → G · **server not reached** → F. **Nothing is stored** in any of them. Try again repeats the check; Not now closes.

**Show your code instead (E, G → I).** Shows this person's code **without** confirming them. They are confirmed only when the other person scans it.

**Scanning (O).** From N's `Scan {name}'s code`, from the closed bar (C), or from E / G on the scanning side. A valid scan of the other person's code for **this date** → **both** confirmed, **met for a fact**, both see Q. A scan counts as the scanner's own I'm here, even outside the window. Unreadable, another date's or another person's code → P, nothing stored.

**{name} is here (J).** From H's or L's link, or K's button via L. Yes → the other person is confirmed, **met for a fact**, both see Q; the confirmed person also sees Date 08's "{name} confirmed you were there" on their next open. Not yet / scrim → closes, nothing stored. **No undo.**

**After your own I'm here (K).** The footer is the date status bar. `{name} is here` opens L (your code for {name} to scan, link to J). Once {name} is confirmed — by their own tap, a scan or J — the bar becomes M (End date only).

**Both by GPS.** If both tap I'm here and both are stored, both see Q too — but `met` stays false (Date 06 / 09 ask "Did you meet?").

**Window edges** (decided 8 Dec 2026). A tap counts when its client time is inside the window **and** within 60 s of server time — so a tap at 19:29:59 that reaches the server at 19:30:01 counts. A client time further than 60 s from server time is ignored; the server's time decides.

**Offline / reopen.** Every state is read from the server on open; a sheet that was open is not restored, the footer and card show the stored state.

**Leaving.** Nothing here ends the date. End date (K, M) is Date 06.

## Data and legal

- **Stored per I'm here:** date ID, user ID, `method` (gps · scan · partner), timestamp; for gps the device location + reported accuracy; for scan the scanned code's ID; for partner the confirming user's ID. **Internal only** — never shown to the other person, never in analytics.
- **Kept at least 1 year** for legal claims, then deleted (`matching-plan.md` §6 item 8, to be reworded from "check-in").
- **No undo, no delete by the user.** A stored I'm here is a fact (rule 7).
- **The code:** a signed token (date ID + user ID + expiry at the date's end). Never contains the location.

## Build inventory

- **Client:** `ImHereBar` (before · open · closed) · `ImHereLocatingSheet` · `ImHereErrorSheet` (nofix · far · save) · `ImHereQrSheet` (confirmed · fallback · arrived) · the real code renderer · `ImHereScanner` (+ error) · `PartnerHereGuard` · `BothHereSheet` · `ImHereFirstSheet` · `DateStatusBar` (two states) · the `unread.arrival` branch of `CoordinateModule` · **`useImHere`** — the one state (`state` none · you · both, `met`, `popup`, `tap()`, `scan()`, `partnerArrived()`), read by Date 01, 05, 06, 07, 09.
- **Server:** the I'm here endpoint (validate window, 50 m, date active, not yet confirmed; serialised per date) · the code issuer and verifier · the partner-confirm endpoint · realtime + push to the other person · the − 10 / + 5 push triggers · per person per date: `confirmed`, `method`, `met`.
- **Not built here:** Date 01's screen and footer slot · Date 06's End date and Report · Date 08's "{name} confirmed you were there" · Date 10's ice-breaker list · push copy · the location gate.

## Acceptance criteria

- [ ] I'm here is enabled only from meet − 10 to meet + 30 of the latest agreed time; before, the button reads `From {meet − 10}` and is disabled; after, the bar shows C
- [ ] A tap with a fix within 50 m inside the window stores an I'm here with method gps; the other person sees N without reloading
- [ ] No fix, more than 50 m, or a failed save store **nothing** and show E, G or F; no screen ever shows a distance
- [ ] "Show your code instead" shows I without confirming the person; the other's valid scan confirms both and shows Q to both
- [ ] A valid scan confirms both, sets `met`, and works after + 30 until the date ends; a wrong or unreadable code shows P and stores nothing
- [ ] J's Yes confirms the other person, sets `met`, cannot be undone; Not yet stores nothing
- [ ] Both GPS taps confirm both and show Q, with `met` false
- [ ] After your own I'm here the footer is K; once the other person is confirmed it is M (End date only)
- [ ] There is no guard before the GPS check, no undo anywhere, and no "check-in" wording in the UI
- [ ] Q shows one ice breaker, different for each person, from Date 10's list
- [ ] The − 10 and + 5 pushes fire once each, only for a person who hasn't tapped
- [ ] The retired components and events are removed
- [ ] Copy matches *Copy — final strings* character for character, with `{name}` repeated, no pronouns
- [ ] **Evidence of done:** attach screenshots of frames A, E, H, J, K, N, O and Q at **375 × 667, 390 × 844 and 430 × 932**. Each must show all copy fully visible — wrapped where needed, never clipped, truncated or shrunk — and the primary action fully visible. Plus one screenshot of A and K at the largest system text size: copy wraps, and the column scrolls only if it still does not fit.

## Tracking

Registry **events.json taxonomy 1.4.38** · **enums.json registry 1.4.44** (updated with this ticket). Family **M — Live Status & Arrival**.

| Event | Source | Change | When |
|---|---|---|---|
| `arrival_confirm_submitted` | client | **RESPECIFIED** | the I'm here tap (GPS check starts) · `date_id`, `entry` §41, `minutes_vs_start` |
| `arrival_confirmed` | server | **RESPECIFIED** | an I'm here was stored for this person · `date_id`, `method` §52 **NEW**, `entry` (gps only), `minutes_vs_start`, `is_first`, `both_confirmed` **NEW**, `met` **NEW**. A scan fires it for **both** people |
| `arrival_check_failed` | client | **NEW** | an attempt stored nothing · `date_id`, `reason` §53 (no_fix · too_far · not_saved · scan_failed), `minutes_vs_start` |
| `arrival_code_shown` | client | **NEW** | your code is shown · `date_id`, `reason` §54 (first · fallback · partner_here), `minutes_vs_start` |
| `partner_confirm_shown` | client | **NEW** | J is shown · `date_id`, `minutes_vs_start`. Not yet fires nothing |
| `arrival_confirm_shown` | — | **RETIRED** | no guard any more. Do not emit, do not reuse |
| `arrival_undone` | — | **RETIRED** | no undo any more. Do not emit, do not reuse |

**Value changes — read these:**
- §41 `arrival_entry`: `date_screen` now means **the I'm here bar**; `coordinate_card` **NEW**; `wrapup` **RETIRED** — an emitter that still sends it is wrong.
- `arrival_confirmed` used to fire on an undoable check-in with no distance check. **Code written for the old meaning compiles and is wrong.** Matching reads "date happened" from `both_confirmed`.

**Rules for this story**
- `screen_viewed` does not fire for any sheet or the scanner — they are overlays on `date_screen` / `date_chat`.
- **Never in a payload:** coordinates, accuracy, distances, the code, the other person's ID.

**Tracking acceptance criteria**
- [ ] Every event above fires per `events.json` 1.4.38 with no invented names; the two retired events no longer fire
- [ ] One `arrival_confirmed` per person per date; a scan produces two (both people), J one (the confirmed person)
- [ ] No payload contains a location, a distance or the code

## Out of scope

End date, Report a problem and their outcomes (Date 06) · what the other side sees after an end (Date 08) · the + 2 h close (Date 09) · push copy · the ice-breaker list (Date 10) · Instant Mode.

## Dependencies

- **Date 01:** `ScreenMatchCoord`, the footer slot, `CoordinateModule`'s hoisted slot
- **Date 02:** the I arrived chip (wires `tap` with `entry: chat_chip`) · **Date 06:** Report's "Tap I'm here first", End date on K / M
- **Date 10:** the ice-breaker list for Q · **Search 04 / Profile 12:** the location gate
- **Server:** the date payload (latest agreed time, the meeting point's coordinates), realtime to the other person, push
- **Shared:** `Button`, `Icon`, `Avatar`, `Card` (`components/shared.jsx`) · `ModalShell` (Search, already built)

## Open before the sprint

- **Push copy** for − 10 / + 5 — temporary copy until the notifications pass.
- **QR library** — pick one that reads from the camera on iOS and Android; the code format is ours.
- **Legal page** — item 8 to be reworded from "check-in" to "I'm here".


## Addendum 1 — 13 Dec 2026 (answers to the developer's questions)

Full text: `03-addendum-1-comment.md` · sheet: `03-addendum-1-spec-sheet.png`. In short:
- **Precise location off** → new sheet `Precise location is off` (`ImHereErrorSheet kind="approx"`: Open settings · Show your code instead · Not now), checked before the distance. Accuracy worse than 100 m with Precise on → "We couldn't find your location". §53 gains `approximate`.
- **Permission texts:** camera `Show Up uses the camera for your profile photos and video, and to scan your date's code at the meeting point.` · location `Show Up uses your location to suggest a meeting point and to confirm you're there when you tap I'm here.`
- **{name}-is-here card from meet + 30:** no I'm here; line `The I'm here window has closed. If {name} is with you, scan {name}'s code.` + `Scan {name}'s code` (filled) + `Open chat`. At meet + 2 h Date 09 replaces the screen — no card state.
- **Location step (Profile 12 / Search 04):** fourth row `Tap I'm here at the meeting point` / `Keep Precise on — you'll need it to tap I'm here at your date.`

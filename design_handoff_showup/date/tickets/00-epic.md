# [Epic] 07a Match & date confirmation

**Type:** Epic · **Priority:** High
**Handoff folder:** `design_handoff_showup/date/` — read `README.md` first, then **`design_handoff_showup/showup-proof-rules.md`** (new with this reissue — the rules every story follows)
**Design source:** Show Up UI kit, section `07a · Match & date confirmation – including Chat` (`ui_kits/show-up/screens-date-chat.jsx`, `screens-date-proof.jsx`, `screens-date-change.jsx`, `screens-date.jsx`, `screens-extras.jsx`; state of 8 Dec 2026)

> ⚠ **Reissued 8 Dec 2026 — the date is now proven by facts, not claims.** This epic replaces the version of 17 Nov 2026 that 07a was built from. Between 27 Nov and 8 Dec the way a date is confirmed was redesigned end to end (`showup-proof-rules.md`). **What is already built has to change**: Date 03, 06, 07, 08 and 09 are **rewritten as new stories** (the old ones are retired), Date 01, 02 and 05 get **update stories**, Date 10 a small addition, and two stories are **new**. Read *What changed* before touching code — most of the old check-in, claim and penalty logic is removed, not adapted.
>
> **Order of authority:** reference file wins on **numbers** · story wins on **behaviour, scope and copy** · PNG wins on **nothing**. And for anything about whether a date counts or is confirmed: **`design_handoff_showup/showup-proof-rules.md` wins over every story.**

## What changed — old → new

| Area | Built (17 Nov) | Now (8 Dec) |
|---|---|---|
| Arrival | **Check-in** any time, with a guard and **Undo**; match told on Close; no distance check — flow 10 decided later | **I'm here**: GPS within **50 m** of the meeting point, from **meet − 10 to meet + 30**, no undo. Fallback: **show your code**; the other scans it. Or the other taps **"{name} is here"** |
| Proof | Claims ("we met", "didn't show up") checked later by flow 10 | **Facts only.** A positive statement from one person ("we met", "{name} is here") is trusted — it can only help. No claim can hurt anyone |
| Show-up Rate | Count of attended dates · penalty points for the red-link cancel | **Last 5 dates**, each confirmed or not (`●●●●○ 4/5`). **No penalties, bans or lockouts** |
| Place | Time **and place** could be changed | **Place is fixed** — "Your meeting point", set at match. Only the **time** can change, until **meet − 0:45** |
| Can't make it | Red link = no-show + penalty; End date in the chat = no review | **Call it off together** in the chat (counts for neither, chat closes, Match again) · **Cancel my date** (message required, counts as 1 date not confirmed) |
| Ending | End date → "How did it go?" for everyone; claims → flow 10 | End date needs your own I'm here; what follows depends on the facts (met for a fact · both by GPS · one side · nobody) |
| Review | Every ending → flow 10 | Only when both were there (or one says they met). Several endings have **no review** |

## What this epic delivers

Everything between **"the two users matched"** and **"the date is over"** — the review where there is one (flow 10), or the outcome screen where there isn't. The match is a binding date. This epic covers the screen both people live on until they meet, the coordination chat, **I'm here**, moving the **time**, calling it off or cancelling, ending the date, what the other person sees, and the automatic close.

**One active date at a time.** While a date is active the user cannot search, like or take another date. **The latest agreed meet time drives everything; the meeting point never changes.**

Entry: a won confirm in Date search (Search 02 / 03). Exit: **flow 10 Review your date** or an outcome screen, per the table in *Every ending*.

## Shape of the flow

```
match ──► Date screen (01) ── meet − 1:30 ──► Coordinate chat opens (02)
              │
              ├── Change meet time (05)  — main screen before the chat opens, chat after; until meet − 0:45
              ├── I can't make it today (02) ──► Call it off together (11) ──► counts for neither · Match again
              ├── Cancel my date (07) ──► "{name} had to cancel"
              │
              ├── at the meeting point, meet − 10 … + 30 ──► I'm here (03) ──► code / "{name} is here" ──► both confirmed
              │
              ├── End date · Report a problem (06) ──► the other side's screen (08) ──► review or outcome
              ├── nobody ends it ── meet + 2 h (09) ──► review or outcome
              └── account blocked / deleted during the date (12) ──► outcome
```

## Stories

| # | Story | Kit artboards (07a) | What it builds | Status |
|---|---|---|---|---|
| 01 | Date screen — **update** | Date 01 · I'm here · 1 · Change · 12 · Call it off · 2b / 3 · Cancel my date · 1 | New footer (I'm here bar → date status bar), one **Change meet time** pill on the locked card (location tile gone), I'm here + call-off states on the Coordinate card, **Cancel my date** link with its new visibility, the `4/5` pill | to write — update |
| 02 | Coordinate chat — **update** | Call it off · 1–6 · Change · 4b | "End date" in the chat **removed**; Call it off together card hosted here (logic in 11); "I arrived" chip runs I'm here; Change location chip removed; early time suggestion shown in the chat | to write — update |
| 03 | **I'm here** — **new, replaces Arrival check-in** | I'm here · 1–5c | The I'm here bar and window, GPS check, too-far / no-fix sheets, the QR code, the scanner, "{name} is here" guard, both-confirmed sheet + ice breaker, the date status bar | to write — new |
| 05 | Change meet time — **update** | Change · 1–18 | **Place change removed** (open place suggestions expire at launch with a line). Deadline meet − 0:45. Answers I agree · Suggest another · **Keep the original** (thread only, a line for both). Defines `change_allowed`: latest slot = end of the other's availability − 30 min. No limit on changes | written 28 Dec — `05-change-update.md` |
| 06 | End date and report — **new, replaces 06** | End date · 1–5, 1m · Report a problem · 1m | End date after your own I'm here; met for a fact skips "Did you meet?"; "didn't show up" end from **meet + 10**; report menu adapts; "I don't feel comfortable" | to write — new |
| 07 | **Cancel my date** — **new, replaces Cancel this date** | Cancel my date · 1–4c | The link and its visibility, the sheet with the **required message**, outcome for both, pair block | to write — new |
| 08 | What the other side sees — **new, replaces 08** | all seven *Date 08* artboards | One outcome per fact, no claims | to write — new |
| 09 | Closed at meet + 2 h — **new, replaces 09** | all six *Date 09* artboards | Five cases, each with its own row and review route | to write — new |
| 10 | Match Mate — **small update** | I'm here · both-confirmed sheet | One ice breaker each, a different one per person, on the both-confirmed sheet | to write — update |
| 11 | **Call it off together** — **new** | Call it off · 1–6, 5b, 5c | The request, agree / keep, expiry at the meet time, chat closes, **Match again** | to write — new |
| 12 | **Account gone during the date** — **new** | the two *Date 10* artboards | Outcome when the other account is blocked or deleted after the date started | to write — new |

**Retired — remove from the build:** Date 03 *Arrival check-in* (check-in, guard, Undo, "{name} has arrived" card), Date 06 *of 17 Nov*, Date 07 *Cancel this date* (penalty guard, `penalty_points`, the canceller's review), Date 08 *of 17 Nov* (the claim frames), Date 09 *of 17 Nov* (one screen for every case), the place-change half of Date 05, and **End date in the chat** (Date 02).

**Build order:** 03 → 01 → 06 · 07 · 11 in parallel → 08 · 09 · 12 → 02 · 05 → 10. 03 first: almost every other story reads its state (`youHere`, `partnerHere`, `met`).

**Not in this epic:** flow 10 Review your date (own epic, rewritten) · flow 11 Show-up Rate screen (own epic, new) · ranking (Matching 01) · push / SMS / WhatsApp / email copy (notifications pass, last) · Instant Mode · Order Ride · the parked AI safety call and "I'm in danger".

## Every ending — one page

The source of truth is `showup-proof-rules.md` §5–§8. ✓ = counts, confirmed · ✗ = counts, not confirmed · — = doesn't count.

| How it ends | Person A | Person B | Review |
|---|---|---|---|
| **Called off together** (agreed before the meet time) | — | — | none · Match again question |
| …but A had already tapped I'm here | ✓ (a fact stands) | — | none |
| **Cancel my date** by A (message required) | ✗ | — (✓ if B had tapped I'm here) | none · B sees "{name} had to cancel" + the message |
| Call-off declined → Cancel my date, or no answer by the meet time | ✗ | as above | none |
| **End date · met for a fact** (code scan or "{name} is here") | ✓ | ✓ | both: met review |
| **End date · Yes**, both tapped I'm here by GPS, no scan | ✓ | ✓ | A: met review · B: "Did you meet?" first |
| **End date · Yes**, B never tapped I'm here | ✓ | ✓ (A's Yes confirms B) | B: "Did you meet?" first |
| **End date · No / "My date isn't showing up"** (from meet + 10) | ✓ | ✗, or ✓ if B had tapped | none |
| **"I don't feel comfortable"** (needs A's I'm here) | ✓ | ✓ (the report means they met — 14 Dec 2026) | A: discomfort form · B: only "Tell us your side" (required) |
| **Auto-close + 2 h · met for a fact** | ✓ | ✓ | both: met review |
| **Auto-close · both tapped by GPS** | ✓ | ✓ | both: "Did you meet?" first |
| **Auto-close · only A tapped** | ✓ | ✗ — ✓ if A's review says they met | A: "Did you meet?" first · B: none, ever — a later ✓ shows in the Show-up Rate (15 Dec 2026) |
| **Auto-close · nobody tapped** | ✗ | ✗ | none |
| **B's account blocked / deleted during the date** | own facts (✓ if tapped, else —) | — | none |

**A fact stands:** once you tapped I'm here, were scanned or confirmed, your ✓ is fixed — nothing the other does afterwards removes it.

## Built once, not per screen

A second copy of any of these is a bug.

- **`ScreenMatchCoord`** — the Date screen. Built by 01. Every other story adds a sheet, a bar or a state to it; **extended, never forked**
- **`CoordinateModule`** — locked / available / unread / I'm here / call-off. Built by 01; states added by 03 and 11
- **The sticky footer slot** — built by 01: `ImHereBar` (03) until your own I'm here, then `DateStatusBar` (03 draws it, 06 wires End date)
- **`useImHere`** — the one I'm here state (window, GPS, code, scan, guard, `met`). Built by 03; read by 01, 05, 06, 07, 09. **Replaces `useArrivedGate`**
- **`ImHereLocatingSheet` · `ImHereErrorSheet` · `ImHereQrSheet` · `ImHereScanner` · `PartnerHereGuard` · `BothHereSheet`** — built by 03
- **`ProofOutcome`** — the one outcome screen (badge, title, body, rows, optional top / extra, CTA). Built by 07; used by 06, 08, 09, 11, 12
- **`DateWrapSheet` · `ReportProblemSheet` · `NoShowGuide` · `UncomfortableStep` · `EndErrorBox`** — built by 06, rebuilt from the kit (props `metConfirmed`, the meet + 10 unlock)
- **`CancelDateConfirmSheet`** — built by 07 (the kit's current one; the old `CancelDateConfirmSheetLegacy` and `CancelDoneSheet` are not built)
- **`CallOffCard` · `MatchAgainQuestion` · `ScreenCalledOffTogether`** — built by 11
- **`ChatDock`** — the chat composer (field + every chip in a 2-column grid). Built by 02; consumed by 05's change screens
- **`TimeChangeSheet` · `ChangeTag` · `BindingNote`** — built by 05 (time only). **`PlaceChangeSheet` is not built**
- **`ShowUpCount`** — the `4/5` pill + info icon (Search 01 builds it; 01 consumes it). **`ShowUpInfoSheet`** — Search 01
- **Consumed, not built here:** `MatchMateCard` (10) · the four-tab `TabBar` and its disabled state (Search 03) · the read-only profile (Search 01) · the location-off screen (Search 04 / Profile 12) · `ModalShell`

**Server, built once:** the date payload (both people, latest **agreed** time, the fixed meeting point) · the unlock at meet − 1:30 · the chat thread · **the I'm here store** (per person: method `gps` · `scan` · `guard`, timestamp, location for GPS) · `met` (scan or guard) · time suggestions with expiry · call-off requests with expiry · the date state machine and per-date serialisation · the **+ 2 h job** · the date record per person (counts · confirmed) that feeds the Show-up Rate.

## Flow-level rules — every story inherits these

**1. One active date at a time.** From the match until the date ends, **Search, Likes and Instant are disabled**; Settings stays open.

**2. The meeting point is fixed; the latest agreed time drives everything** — the card, the chat unlock (meet − 1:30), the I'm here window (meet − 10 to + 30), the "didn't show up" unlock (meet + 10) and the + 2 h close. A pending suggestion never moves anything.

**3. Time changes only, inside the other person's availability, until meet − 0:45.** Before the chat opens: the **Change meet time** pill on the locked card. After: the chat chip. Not agreed → the original time stays binding. Hidden once either person tapped I'm here.

**4. I'm here is the only proof.** Within 50 m, meet − 10 to + 30. GPS fails → show your code. Scan → both confirmed. Both by GPS without a scan → each confirmed, not "met for a fact". "{name} is here" (guard, no undo) → the other is confirmed and they met for a fact. Scan and "{name} is here" stay possible after + 30 until the date ends. **No undo.** UI says **I'm here**; never "check-in" (that's the 48 h Check-In).

**5. A positive statement helps; nothing hurts.** "We met" or "{name} is here" from one person confirms the other. No answer, report or review ever removes someone's ✓ or marks them as a no-show.

**6. Can't make it.** **Call it off together** (story 11) — from the chat after "I can't make it today", until the meet time; agreed → counts for neither, the chat closes, Match again. **Cancel my date** (07) — until your own I'm here, message required, counts as 1 date not confirmed; the two never see each other in Search again. The red link is **gone for good** once you suggested another time or sent "I can't make it today".

**7. Ending.** End date only after your own I'm here. Every ending follows *Every ending* above. Ending closes the date for both.

**8. Names are always the other person's real name; no pronouns in copy** (`{name}`, never "her").

**9. Hidden until real.** A control whose back end isn't built ships hidden, not disabled.

**No absolute Y positioning, anywhere.** One scroll container per screen, nested flex columns, sticky footers, chrome on `env(safe-area-inset-*)`.

## Data and legal

- **I'm here record:** method, timestamp, user ID, date ID, and for GPS the device location + accuracy. **Internal only** — never shown to the other user, never in analytics. Kept at least 1 year for legal claims (`matching-plan.md` §6 item 8, to be reworded from "check-in" to "I'm here").
- **Cancel my date message:** shown to the other person once; stored with the date record.
- **Date record per person:** counts · confirmed — the input for the Show-up Rate (last 5) and Reliability in ranking (`matching-plan.md` §2).
- **No Places data** — the place-change feature is removed.

## Tracking

Family **K — Date Coordination**, **L — Chat Metadata**, **M — Arrival** in `design_handoff_showup/tracking/events.json`. **The registry is updated before each story is pasted** (registry first, always): each new or rewritten story carries its own Tracking section with every event it adds, respecifies or retires. Expected retirements: `arrival_undone`, the `arrival_confirm_*` pair (replaced by I'm here events), `date_ended_in_chat` (End date in the chat is gone), `penalty_points` on `date_cancelled`, and the place values of the change events.

**Never in a payload:** coordinates, distances in metres, chat text, the cancel message, the meeting point's address.

Cite event names in every story; never describe them. Never run Jira's "improve description" over a pasted ticket.

## Device matrix

375 × 667 · 390 × 844 · 430 × 932. Check 375 × 667 first. All copy fully visible — wrapped, never clipped or shrunk; plus one screenshot at the largest system text size.

## Dependencies

- **Date search (Search 02 / 03)** — the won confirm that creates the date · **Search 01** — `ShowUpCount` (`4/5` pill) and `ShowUpInfoSheet` · **Search 03** — `TabBar` · **Search 04 / Profile 12** — location off
- **Check-In 02** — availability, for time changes
- **Flow 10 Review your date (rewritten)** — the met review, the "Did you meet?" review, "Tell us your side", the reporter's form. **Until flow 10 ships, every review CTA ships hidden** and the outcome screens end on *Find your next date*
- **Server:** the date payload and state machine · I'm here store · suggestions and call-off requests with expiry · the + 2 h job · the date record

## Definition of done — epic level

- [ ] Two users who match reach the right outcome — screen, review or none, count and confirmed — for **every row** of *Every ending*, on all three devices
- [ ] I'm here works only within 50 m and inside meet − 10 to + 30; the code, the scan and "{name} is here" work as specified; there is no undo
- [ ] No place change exists anywhere; a time suggestion not agreed by meet − 0:45 leaves the original binding
- [ ] Cancel my date requires a message, and the other person sees it; the link disappears once the user suggested a time or sent "I can't make it today"
- [ ] No penalty, ban, lockout, percentage or "no-show" verdict appears anywhere in 07a
- [ ] `ScreenMatchCoord`, `CoordinateModule`, `useImHere` and `ProofOutcome` exist **once each**; the retired components are removed
- [ ] Every event fires per `events.json`, with no invented names

## Out of scope

Flow 10 and flow 11 (own epics). Ranking (Matching 01). Push, SMS, WhatsApp and email copy. Instant Mode. Order Ride. The AI safety call and "I'm in danger" (parked).

## Open — epic level

None of these blocks a 07a story.

- **Notification copy** — the − 10 / + 5 I'm here pushes, call-off, "{name} had to cancel" and the other date pushes (notifications pass, after the whole app is settled).
- **Legal page** — reword §6 item 8 ("check-in" → I'm here) and rewrite item 9 (Show-up Rate) for the Terms of Use.

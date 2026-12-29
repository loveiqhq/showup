# Show Up — proof rules ("I'm here")

Decided 27 Nov 2026. Replaces claims, verdicts and penalties. Every flow pass in `proof-rework.md` is checked against this file. Change a rule here first, then the kit.

## 1 · Principle
A date counts only on technical facts. No user claim can hurt another user. A positive statement from one person ("we met", "{name} is here") is trusted — it can only help.

## 2 · The date record
Per person, per date: **counts as a date** yes / no · **confirmed** yes / no.

Shown on the profile: the **last 5 dates** — "4 of 5 confirmed". Before the first counted date: **New**. Late time is never shown.
- **Display** (8 Dec 2026): a pill with one dot per counted date (max 5, filled = confirmed), then "4/5" and an info icon — e.g. ●●●●○ 4/5 ⓘ. Fewer than 5 counted dates → only that many dots (●● 2/2). No counted date → "New" ⓘ (shortened 8 Dec 2026, was "New in the App" — too wide next to the meet time on the 1-up card). Tapping the pill opens a sheet: "{name} showed up to 4 of the last 5 dates" + what confirmed / not confirmed means + only the last 5 count. It never says which date wasn't confirmed or why. No pronouns in this copy.

## 3 · Place and time
- The place is fixed at match: **"Your meeting point"** — the suggested middle point. Where they go afterwards is up to them. No location change, anywhere.
- Meet time changes only via the picker, inside the other person's availability, and need the other's agreement. Changes close at **meet − 45 min**. Not agreed → the original time stays binding.
- When the other person proposes a time you can't do: **Suggest another · Keep the original** (chat suggestion card; the Coordinate card keeps Open chat · I agree). Keep the original posts a line for both: "You kept {time}." / "{name} kept {time}." (28 Dec 2026). No limit on how often the time changes. **Latest suggestable time = end of the other's availability − 30 min** (the 30-minute date has to fit). Open place suggestions at launch of the Date 05 update expire with "Place changes are no longer possible, so {place} stays." Calling it off goes through "I can't make it today" → Call it off together (29 Nov 2026).

## 4 · "I'm here"
- Possible within **50 m** of the meeting point, from **meet − 10** to **meet + 30**. The 50 m check runs **on the server** (8 Dec 2026). A tap counts when its client time is inside the window and within 60 s of server time (8 Dec 2026).
- Pushes: **meet − 10** ("You can tap I'm here") and **meet + 5** ("Are you there? Tap I'm here").
- The chat chip "I arrived" runs the same action.
- If GPS fails (too far, no fix): **Show your code instead**.
- **Approximate location** (Precise off, 13 Dec 2026): I'm here can't work with it — the app says "Precise location is off" (Open settings · Show your code instead), never "move closer". A precise fix with accuracy worse than 100 m counts as no fix.
- No undo.

## 5 · Confirming both
Whoever taps "I'm here" first gets the **QR screen**. The second person's main action is **I'm here** (GPS); **Scan {name}'s code** is secondary, and becomes the path when their GPS fails (29 Nov 2026).
- **Scan** → both confirmed. A scan counts as the scanner's "I'm here". Both see the fun entry question — one Match Mate ice breaker each, **a different one per person** (29 Nov 2026).
- **Both tapped "I'm here", no scan** → both confirmed. Both see the ice breaker too (29 Nov 2026).
- **"{name} is here"** on the QR screen (behind a guard sheet, no undo) → the other person is confirmed. They see "{name} confirmed you were there" on their next open, then the review.
- Scan and "{name} is here" stay possible after + 30, until the date is ended.

## 6 · Ending a date
- Only after your own "I'm here", from the meet time (9 Dec 2026: before the meet time the End date button is disabled and reads "From {meet}"; "I don't feel comfortable" → Head out now is not held back to the meet time). Ending because the other **didn't show up** (End date → No, or Report a problem → "My date isn't showing up") is possible from **meet + 10** (6 Dec 2026): before that the button reads "You can end the date from {meet + 10}", after it "It's been 10+ minutes — end date".
- **Met confirmed** (4 Dec 2026) — a **code scan**, or one person confirmed the other (**"{name} is here"**): they met for a fact. No "Did you meet {name}?": End date goes straight to "Thanks for showing up" → **End date and review**, and the review is the **met version** — no attendance questions (show up, on time / late, place, time) and no "Why we ask": only *How was your time with {name}?* and *Send {name} a charm*. The same met review opens after the automatic close at meet + 2 h and after "{name} confirmed you were there". Other ways out: Report a problem — with only **"I don't feel comfortable"**; "My date isn't showing up" is gone once they met for a fact (4 Dec 2026). If one ends it that way, the other's review is **only "Tell us your side"** (required, never shown to the reporter) — no attendance questions, no "How was your time", no charms; they don't match again.
  - **Show-up Rate when met confirmed** (4 Dec 2026): the date counts as **confirmed for both**, however it ends — End date, the automatic close, or "I don't feel comfortable" (*A fact stands*, §7). **Not** this case: both tapped "I'm here" by GPS without a scan or a confirmation — see the next point.
- **Both tapped "I'm here" by GPS, no scan, no confirmation** (4 Dec 2026): each keeps their own ✓ (*A fact stands*); no answer in the review changes it. The ways out stay as they are (End date, Report a problem with both options). No nudge to scan. If one ends with **Yes, we met**, that person gets the **met review**. The other sees "{name} ended the date, stating you both have met", then a review that opens with **"Did you meet {name}?"** (no attendance questions, no "Why we ask"): Yes → *How was your time* + charms · No → sent, no further questions. The automatic close at meet + 2 h opens the same review for both. If they can't find each other on the spot, the chat is the way ("I can't spot you").
- **One ends with "Yes, we met", the other never tapped "I'm here"** (7 Dec 2026): the Yes confirms the other (a positive statement only helps, §1). They see "{name} ended the date, stating you both have met", then the review that opens with **"Did you meet {name}?"** — same as above. Their ✓ stays whatever they answer. (A confirmation via "{name} is here" is met for a fact and keeps the met review.)
- **"Did you meet {name}?"** (every case except met confirmed) Yes → both confirmed, review · No → "Thanks for waiting", no review. If the other had tapped "I'm here" too, they keep their ✓ and see "{name} ended the date — you didn't find each other", no review (29 Nov 2026).
- Ending closes the date for both. The other can no longer tap "I'm here".
- Nobody ends it → closes automatically at **meet + 2 h**; each outcome follows the facts.
  - **Only one tapped "I'm here"** (7 Dec 2026): that person is confirmed and gets the review that opens with **"Did you meet {name}?"**. Their **Yes confirms the other** after all (a positive statement from someone proven there, §1). The other gets **no review and no extra screen** (15 Dec 2026, was: "{name} confirmed you met" + review) — the confirmation shows up later in their Show-up Rate (flow 11). No → the other stays not confirmed. Until then the other sees "not confirmed — unless {name} confirms in her review that you met".
  - **Nobody tapped** → not confirmed for both, no review. Deliberately **no** mutual "was the other there?" here (7 Dec 2026): with no fact at all, two accounts could confirm each other without meeting.
- "I don't feel comfortable" (needs the reporter's own "I'm here" — confirmed 9 Dec 2026: before it, Report shows "Tap I'm here first" and the way out is Cancel my date. **After meet + 30 without your own "I'm here"** (22 Dec 2026): Report a problem drops "My date isn't showing up"; "I don't feel comfortable" shows "I'm here closed at {meet + 30}." / "Without your I'm here, we can't tell {name} you were there." with one **OK**) stays: discomfort form for the reporter, and for the other a review with the discomfort headline and **only "Tell us your side"** (required, never shown to the reporter) — in every case, met or not (7 Dec 2026). No attendance questions, no "How was your time", no charms; they don't match again. **The date counts as confirmed for both** (14 Dec 2026, was: each by their own facts): feeling uncomfortable with {name} means they met, so the report confirms {name} like "Yes, we met" does. The reporter's form promises no sanctions (§10): "Our team reviews every report and acts on it."

## 7 · Can't make it
Two paths (29 Nov 2026): the **Cancel my date** link (renamed 8 Dec 2026, was "Cancel this date" / "Cancel alone") · the chat (after "I can't make it today") = Call it off together. The chat's "End the date" card is replaced by the Call it off together card.
- **Call it off together** — from the chat, until the meet time (not after). Only the person who sent "I can't make it today" can ask, once per date (10 Dec 2026); after a decline and Keep the date the offer doesn't come back. Cancel my date on the declined card asks once with a short confirm, no new message (10 Dec 2026). The chat's "I can't make it today" chip is hidden from the meet time on and after your own I'm here (18 Dec 2026) — sending it would remove the red link with no way out left. The other is asked (date screen, chat, push): Agree · Keep the date. Agreed → **the date counts for neither**. No answer by the meet time → becomes a solo cancel. A message alone, without agreement, changes nothing.
  - **The chat closes** once both agree (4 Dec 2026). The cards only say that the chat closes — the app never suggests or mentions exchanging numbers or meeting another day; whatever two people arrange in the chat before agreeing is up to them, not part of the product. Same-day changes stay with Change meet time.
  - **Match again** (4 Dec 2026): after agreeing, each is asked privately on the outcome screen: "Are you open to matching with {name} again in the future?" Yes · No. Only a **mutual Yes** lets them appear to each other in Search again (counts as `would_meet_again`, see `matching-plan.md` rule 6). No, or no answer, = not again. Neither ever sees the other's answer.
  - **Before the chat opens** (decided 8 Dec 2026): no Call it off together — that stays true to the core promise (say when you're free, choose who you like, you will meet). Before the chat opens the ways out are **Change meet time** or **Cancel my date**.
- **Cancel my date** — until your own "I'm here" (1 Dec 2026; being confirmed counts as your own "I'm here"), by any path (after it, the link is gone; you leave via End date → No, your ✓ stays). **A message is required** (8 Dec 2026): "Tell {name} why", 20–300 characters (10 Dec 2026); the other sees **"{name} had to cancel"** with that message. Canceller: **1 date, not confirmed**. The other: **the date does not count** — unless they are already confirmed (see *A fact stands*). Only an agreed Call it off together counts for neither.
  - **The link is gone for good** (8 Dec 2026) once **you** suggested another time (main screen, chat or the cancel sheet — agreed, declined or unanswered, it never comes back) or sent **"I can't make it today"** in the chat. From then on the way out is the chat: Call it off together; if {name} taps Keep the date, the card's **Cancel my date** counts against you (your "I can't make it today" message is what they see); no answer by the meet time = your cancel. A plain chat message ("running late") doesn't remove the link. This closes the loop of suggesting a time just to cancel for free. The two **never see each other in Search again** (both directions, permanent; kept from 16 Nov 2026). Not after Call it off together.
- **A fact stands** (29 Nov 2026): once you've tapped "I'm here", been scanned or been confirmed, your ✓ is fixed. Nothing the other does afterwards removes it — a solo cancel or a call-off together included.
- Not tapping "I'm here" in the window = not confirmed (the date counts).

## 8 · Outcomes
| Situation | A | B | Review |
|---|---|---|---|
| Called off together | — | — | none |
| A cancels (Cancel my date) | date, ✗ | — | none |
| Both "I'm here" / scan / confirm / "We met" | ✓ | ✓ | both |
| Both "I'm here", didn't find each other | ✓ | ✓ | opens with "Did you meet?" — No ends it |
| A "I'm here", B never came | ✓ | date, ✗ | none |
| A "I'm here", B didn't tap, auto-close, A says "we met" (7 Dec 2026) | ✓ | ✓ | both, "Did you meet?" first |
| Nobody "I'm here" (met or not) | date, ✗ | date, ✗ | none |
| A "I don't feel comfortable" → Head out now (14 Dec 2026) | ✓ | ✓ | A: discomfort form · B: only "Tell us your side" |
| Account blocked / deleted before the meet time (16 Dec 2026: "Your date is off.") | — | — | none |
| B's account blocked / deleted during the date (7 Dec 2026, rare) | own facts: ✓ if tapped, else — | — | none |

Deleting your own account in the app is refused while a date is on (16 Nov, kept 16 Dec 2026) — it would be a free way out.

✓ = date, confirmed · — = does not count.

## 9 · Review
Only when both were there. **How it felt + charms.** No attendance, lateness or place questions (lateness → backlog). Discomfort / safety forms stay.

## 10 · Consequences
**No bans, no suspensions, no lockouts.** The number is information. It feeds search ranking (Reliability in `matching-plan.md`) and the Premium filter (Any · 3+ of 5 · 4+ of 5; **New is always shown**).
- **Filter with fewer than 5 dates** (8 Dec 2026): the filter counts **missed dates** — "3+ of 5" = at most 2 not confirmed, "4+ of 5" = at most 1. So 2/2 passes both, 2/4 passes neither.
- **Reliability** (8 Dec 2026): steps by not-confirmed dates — New 0.9 · all confirmed 1.0 · one 0.9 · two 0.75 · three or more 0.5 (`matching-plan.md` §2).

## 11 · Terms
- **"I'm here"** — the date check-in. Never call it "check-in" — **Check-In** is the 48hrs availability flow (04).
- **Show-up Rate** keeps its name.
- **Meeting point**, **Cancel my date** (the link and the action; replaces "Cancel this date" and "Cancel alone", 8 Dec 2026), **Call it off together**.

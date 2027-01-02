# 30 Dec 2026 · Philipp's comments on SHOWUP-212, 216, 220 and 221

Newer than the tickets and reference files beside it: where they differ, this wins. The checkers in
`mobile/welcome-screen/audit/` read the table through `dec30.py`.

"Meeting point" is the only term for the place, everywhere in the app: never meeting spot, meeting place, meeting
location, venue or "the spot". Strings not in the table wait for Philipp's copy.

| Ticket | Was | Now |
|---|---|---|
| SHOWUP-212 | `Running late / Can't find your date at the spot? Tell {name} here!` | `Running late / Can't find your date at the meeting point? Tell {name} here!` |
| SHOWUP-216 | `Your date screen needs your location. It gets you to the meeting place and lets you tap I'm here when you arrive, so {name} knows you're there.` | `Your date screen needs your location. It gets you to the meeting point and lets you tap I'm here when you arrive, so {name} knows you're there.` |
| SHOWUP-216 | `We use your location to show you people within your distance, pick a fair halfway venue and guide you there on the day.` | `We use your location to show you people within your distance, set a fair meeting point halfway between you and guide you there on the day.` |
| SHOWUP-220 | `I'm here at the meeting spot — see you soon!` | `I'm here at the meeting point — see you soon!` |
| SHOWUP-221 | `{name} suggested · Meeting place` | `{name} suggested · Meeting point` |

## SHOWUP-221, behaviour

- **Suggest another is hidden whenever the time picker would be empty** (no later slot fits). On the Date screen's
  request card only `I agree` stays; in the chat card `Keep the original` stays too.
- **Keep the original fails** (no connection): `Couldn't send. Check your connection and try again.` The card stays open.
- **"Messaging opened at …" line:** only the person who has to answer sees it.
- **Place retired card (H):** the card's label reads `Meeting point`.

## SHOWUP-219 (description updated)

Before the meet time the date counts for nobody, even after an I'm here. From the meet time it counts by the remaining
person's own facts.

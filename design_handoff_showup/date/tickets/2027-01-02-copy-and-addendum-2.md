# 2 Jan 2027 · Philipp's comments on SHOWUP-211, 216, 220 and 221

Newer than the tickets, the reference files and the 30 Dec note beside it: where they differ, this wins. The checkers in
`mobile/welcome-screen/audit/` read the table through `dec30.py`.

"Meeting point" is the only term for the place, and nothing promises that it is "safe", "curated" or "public".

| Ticket | Was | Now |
|---|---|---|
| SHOWUP-220 | `A safe, curated meeting spot — so you can focus on each other, not on logistics.` | `A meeting point halfway between you — so you can focus on each other, not on logistics.` |
| SHOWUP-220 | `Only pick hours when you can **actually be at a meeting spot** — make sure you have time for the transit.` | `Only pick hours when you can **actually be at the meeting point** — make sure you have time to get there.` |
| SHOWUP-220 | `We pick the place` | `We set the meeting point` |
| SHOWUP-220 | `a safe, public spot halfway between you` | `halfway between you` |
| SHOWUP-220 | `We'll let you know about new matches, meet time or location changes and date cancellations.` | `We'll let you know about new matches, meet time changes and date cancellations.` |
| SHOWUP-221 | `The original time and place stay.` | `The original time stays.` |
| SHOWUP-221 | `Die ursprüngliche Zeit und der Ort bleiben.` | `Die ursprüngliche Zeit bleibt.` |

## SHOWUP-221, place suggestions

Removed entirely: the launch clean-up, the `retired` status, frame H ("No longer possible") and the chat line
`Place changes are no longer possible, so {place} stays.` Old place suggestions go with the test data. Frames A to G stay.

## SHOWUP-211 / 216, Date 03 addendum 2: scan after the window

Only after meet + 30, and only without your own I'm here. Before that nothing changes.

- **Bar:** `The I'm here window has closed. With {name}? One of you shows a code, the other scans it.` Two buttons side by
  side, 46 high, in the old scan button's style: `Show my code` (`users`) and `Scan {name}'s code` (`camera`).
- **Show my code** opens the code sheet without an I'm here: no "Confirmed" badge, no "Confirm {name} is here instead".
  Title `Show {name} your code`, body `The I'm here window has closed, but a scan still works. When {name} scans this, you're both confirmed.`,
  note `Only works for this date, tonight.`, button `Done`.
- Either person shows or scans; one scan confirms both as met: the "You're both here" sheet with an ice breaker each,
  then the normal bar with End date.
- No scan and no I'm here: no End date, and Date 09 closes the date at + 2 h, not confirmed for both.
- The Coordinate card's "window closed" state, the scanner and its error state are unchanged.
  "{name} is here" still needs your own I'm here.

# [Matching 01] When a match can happen and its meet time — update

**Parent:** [Epic] Date search (`search/tickets/00-epic.md`) · **Type:** Story (server) · **Priority:** Highest — a bug fix, before Date 10
**Updates:** [Matching 01] Search ranking (27 Oct 2026), **as built**, and the server parts of **Search 01, 02 and 03** that compute the meet time or close a like. Only what is named here changes.
**Repo:** `loveiqhq/showup` (NestJS + PostGIS). **No client work** — every screen already shows what the server sends.
**Attachments:** `matching-01-match-time-update-attachment.zip`. **No spec sheet, no reference file** — no screen changes; the worked examples below are the spec and the unit tests.
**Blocked by:** nothing.

## Description

Check-In 02 promises a **1-hour meet buffer**: *"At 7pm you get a Match. Your overlapping availability is 6pm–11pm. We suggest meeting at 8pm, so you both can arrive on time."* The server doesn't apply it yet:

- the feed only asks for **≥ 1 h of overlap in total** (filter 2), not whether a date still fits;
- the meet time is the **start of the earliest overlap**, which can already be in the past;
- a like only closes when **no overlap is left**, so it can still be confirmed when there's no time to get there.

So today a match can get a meet time that's in the past or outside both people's availability. Example: overlap 18:00–19:00, match at 18:30 → shown "18:00 today"; with the buffer it would be 19:30, after both people's time ends.

This story adds **one server rule** and uses it everywhere a match can start.

## The rule — `meetTime(A, B, now)`

One server function. Returns `{ meet_at, meet_day }` or **null**.

1. Take the overlap of A's and B's Check-In hours (today and tomorrow). If there are several overlap windows, go through them in time order.
2. In a window: **`meet_at` = the later of (window start) and (now + 1 h), rounded up to the next quarter hour.**
3. The window works only if **`meet_at` + 30 min ≤ window end** (the 30-minute date has to fit; nothing is needed after it).
4. Return the first window that works. None works → **null** ("no date fits").

`meet_day` is `today` or `tomorrow` for `meet_at`, as built. Config: `meet_buffer_min: 60`, `date_length_min: 30`, `meet_round_min: 15` — part of the ranker config, versioned with `ranker_version`.

Check-In hours are whole hours (Check-In 02), so a window is always at least 1 h long.

## Where it's used

| Where | Built today | Now |
|---|---|---|
| **Feed filter 2** (Matching 01) | A's and B's hours overlap by ≥ 1 h | `meetTime(A, B, now)` is not null |
| **`meet_at` / `meet_day` in every payload** — feed, profile (Search 01 meet card), grid (Search 02), Likes list (Search 03), availability status call | start of the earliest overlap still ahead | `meetTime(...).meet_at / meet_day` |
| **Availability status call** (Search 02, reused by 03) | `no_overlap` when no overlap is left | `no_overlap` when `meetTime` is null |
| **Confirm date** — the mutual-like endpoint (Search 02 / 03) | refused only as `matched` or no overlap left | also refused as `no_overlap` when `meetTime` is null **at the moment the confirm reaches the server** |
| **The new date's meet time** (hand-over to 07a) | earliest overlap start | `meetTime(...).meet_at` computed in the same transaction as the winning confirm |
| **Like expiry** (Search 03) | closes when no overlap is left | closes as soon as `meetTime` is null; `closed: no_overlap`, `like_withdrawn` `reason: no_overlap` |

**Unchanged:** filter 1 (B has ≥ 2 h left), every other filter, the score (Time's *Soon* and *Length* still use the overlap, as built), the multipliers, ordering, random picks, the confirm serialisation (first to arrive wins), the sorry sheets and closed cards. The value `no_overlap` keeps its name and its copy ("Out of time — you and {name} have no time left to meet.") — only what triggers it changes.

**Note on Time · Length:** the 27 Oct ticket says Length is never below 0.25 because filter 2 guaranteed ≥ 1 h. Under the new rule, any profile that passes has at least 1 h 30 min of overlap still ahead (1 h buffer + 30 min), so Length ≥ 0.375. Nothing to change in code; update the comment.

## Pipeline — in this order (changed step in bold)

1. **Filter** → the eligible pool: hard filters + soft range, with **filter 2 = `meetTime` not null**.
2. Score · 3. Multiply · 4. Gate · 5. Order · 6. Random picks · 7. Emit `search_feed_ranked` — as built.

## Like expiry — when to run it

A like closes at the first moment `meetTime` turns null. Either check open likes on a short schedule (every minute is enough) or schedule each like's close at the computed moment and re-schedule when either Check-In changes. The **status call and the confirm endpoint always compute live**, so a delayed job can never let a confirm through that no longer fits.

## Worked examples — build these as unit tests

Overlap windows are given directly. `now` is local time.

| # | Overlap | now | Expected |
|---|---|---|---|
| 1 | 18:00–22:00 today | 14:00 | `meet_at` 18:00 today (window start is later than 15:00) |
| 2 | 18:00–22:00 today | 19:00 | 20:00 today (the Check-In 02 example) |
| 3 | 18:00–22:00 today | 19:10 | 20:15 today (20:10 rounded up) |
| 4 | 18:00–22:00 today | 20:30 | 21:30 today — 21:30 + 30 = 22:00 ≤ 22:00, the last moment that works |
| 5 | 18:00–22:00 today | 20:31 | **null** — 21:31 → 21:45, + 30 = 22:15 > 22:00 |
| 6 | 18:00–19:00 today | 18:20 | **null** — 19:30 is after the window. *(Built today: eligible, shown "18:00 today")* |
| 7 | 18:00–19:00 today · 12:00–15:00 tomorrow | 18:20 | 12:00 **tomorrow** — today fails, tomorrow's start is later than 19:20 |
| 8 | 18:00–22:00 today | 20:00 | 21:00 today |

**Confirm and expiry, same overlap 18:00–22:00:**

| # | Event | Expected |
|---|---|---|
| 9 | Like sent 14:00, confirmed 20:20 | match; the date's meet time is **21:30** (20:20 + 1 h = 21:20 → 21:30; ends 22:00) |
| 10 | Like sent 14:00, confirmed 20:45 | refused `no_overlap` → the existing "Out of time" sorry sheet; `like_confirm_failed` `reason: no_overlap` |
| 11 | Like sent 14:00, never confirmed | closes **just after 20:30** — at 20:30 it still fits (example 4), at 20:31 it doesn't (example 5); `like_withdrawn` `reason: no_overlap` |
| 12 | Status call at 19:10 for a card shown at 14:00 | `available`, `meet_at` 20:15 — the card's meet chip shows the new time (as built) |

## Acceptance criteria

- [ ] All twelve worked examples pass as unit tests
- [ ] No profile in the feed, no card and no status answer carries a `meet_at` that is less than 1 h away or whose 30-minute date would end outside the overlap
- [ ] A confirm that reaches the server when no date fits any more is refused with `no_overlap`, also when the expiry job hasn't run yet
- [ ] A won confirm creates the date with the meet time from the same `meetTime` call
- [ ] The three numbers are config (`meet_buffer_min`, `date_length_min`, `meet_round_min`) and changing one needs no release
- [ ] **Evidence of done:** the unit test run, plus one real `like_withdrawn` with `reason: no_overlap` and one `like_confirm_failed` with `reason: no_overlap` from staging

## Tracking

Taxonomy **1.4.45 → 1.4.46** · registry **1.4.53 → 1.4.54** (in the attachment, `tracking/`). `event_count` unchanged (309).

- **§36 `like_close_reason` — `no_overlap` redefined:** no date fits any more. The value name stays.
- `like_withdrawn` and `like_confirm_failed` — same payload; their `no_overlap` now follows the new rule.
- `search_feed_ranked` — unchanged; `ranker_version` changes because the config gets three new values.

## Out of scope

Reliability from the Show-up Rate (decided 8 Dec) — that comes with the Search pill update, once the counted dates exist. Changing the meet time after the match (Date 05). Any screen or copy change.

## Dependencies

- **Reads from:** Check-In 02 (the chosen hours).
- **Used by:** Search 01, 02, 03 (payloads, status call, confirm, expiry) and 07a (the date's meet time at creation).

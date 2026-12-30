/**
 * Date search, story 01 (SHOWUP-184): the rules the Search payload is built from, as plain
 * functions so each is tested on its own (`search.spec.ts`).
 *
 * Three of them exist on the phones too and must agree with them: the 7am Check-In day
 * (`CheckInRules.kt` / `.swift`, `checkInDays`), the rounded distance (`searchDistance`) and the
 * meet day. The server computes the payload so the phone never needs an exact distance or the
 * other person's hours -- "Hidden fields never reach the client" and "Distance arrives rounded".
 */

/** One run of committed hours (a `check_ins` row): `[start, end)`. */
export interface HourSpan {
  start: Date;
  end: Date;
}

const MINUTE_MS = 60_000;
const HOUR_MS = 60 * MINUTE_MS;

/** "A Check-In day runs 7am → 7am" (Check-In 02). The same constant as `CHECK_IN_DAY_START`. */
export const CHECK_IN_DAY_START_HOUR = 7;

/**
 * Distance as the hero shows it: `0` for "< 1 km", otherwise whole kilometres (`~N km`). Never the
 * exact value -- this is all the client receives.
 *
 * Under one km is decided on the metres, not on the rounding: 900 m rounds to 1 km and is still
 * "< 1 km".
 */
export function roundedDistanceKm(meters: number): number {
  if (!(meters >= 1000)) return 0;
  return Math.round(meters / 1000);
}

/** The three numbers the meet time is worked out from: part of the ranker config, under its version. */
export interface MeetRules {
  /** At least this long between now and the date, so both can get there. */
  meet_buffer_min: number;
  /** The whole date has to fit inside both people's hours. */
  date_length_min: number;
  /** Meet times fall on these steps of the clock. */
  meet_round_min: number;
}

/**
 * When two people can still meet, or null when no date fits any more -- the ONE answer behind the
 * feed's filter 2, every `meet_at`, the `no_overlap` status, a like's expiry and the new date's time
 * (Matching 01 update, SHOWUP-222).
 *
 * In each window both hold, in time order: the later of the window's start and `now` + the buffer,
 * rounded up. The first window the whole date still fits in wins.
 */
export function meetTime(
  a: readonly HourSpan[],
  b: readonly HourSpan[],
  now: Date,
  rules: MeetRules,
): Date | null {
  // Steps of the UTC epoch are local quarter-hours too: every IANA offset in use is a multiple of 15.
  const step = rules.meet_round_min * MINUTE_MS;
  const earliest = now.getTime() + rules.meet_buffer_min * MINUTE_MS;
  for (const w of overlapWindows(a, b)) {
    const at = Math.ceil(Math.max(w.start, earliest) / step) * step;
    if (at + rules.date_length_min * MINUTE_MS <= w.end) return new Date(at);
  }
  return null;
}

/** The windows both people hold, in time order; hours stored back to back are one window. */
export function overlapWindows(
  a: readonly HourSpan[],
  b: readonly HourSpan[],
): Interval[] {
  return mergeIntervals(
    a.flatMap((x) =>
      b.map((y) => ({
        start: Math.max(x.start.getTime(), y.start.getTime()),
        end: Math.min(x.end.getTime(), y.end.getTime()),
      })),
    ),
  );
}

/** `[start, end)` in epoch ms. */
export interface Interval {
  start: number;
  end: number;
}

/** Intervals sorted and merged, empty ones dropped, so an hour two spans both hold is counted once. */
export function mergeIntervals(spans: Interval[]): Interval[] {
  const sorted = spans
    .filter((s) => s.end > s.start)
    .sort((p, q) => p.start - q.start);
  const out: Interval[] = [];
  for (const s of sorted) {
    const last = out[out.length - 1];
    if (last && s.start <= last.end) last.end = Math.max(last.end, s.end);
    else out.push({ ...s });
  }
  return out;
}

/** Whether `zone` is an IANA time zone this runtime knows. */
export function isTimeZone(zone: string | null | undefined): zone is string {
  if (!zone) return false;
  try {
    new Intl.DateTimeFormat('en-US', { timeZone: zone });
    return true;
  } catch {
    return false;
  }
}

interface LocalParts {
  year: number;
  month: number;
  day: number;
  hour: number;
  minute: number;
  second: number;
}

export function localParts(instant: Date, zone: string): LocalParts {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone: zone,
    year: 'numeric',
    month: 'numeric',
    day: 'numeric',
    hour: 'numeric',
    minute: 'numeric',
    second: 'numeric',
    hourCycle: 'h23',
  }).formatToParts(instant);
  const get = (type: Intl.DateTimeFormatPartTypes): number =>
    Number(parts.find((p) => p.type === type)?.value);
  return {
    year: get('year'),
    month: get('month'),
    day: get('day'),
    hour: get('hour'),
    minute: get('minute'),
    second: get('second'),
  };
}

/**
 * The Check-In day an instant falls in, as a sortable day number: the local date of its 7am, so
 * 01:00 belongs to the evening before. Read from the WALL CLOCK, not by subtracting seven hours: on
 * the night the clocks change, 7am local is not seven hours after midnight.
 */
function checkInDayNumber(instant: Date, zone: string): number {
  const p = localParts(instant, zone);
  const day = Date.UTC(p.year, p.month - 1, p.day) / (24 * HOUR_MS);
  return p.hour >= CHECK_IN_DAY_START_HOUR ? day : day - 1;
}

/**
 * `today` or `tomorrow` for the meet card and the Be sure line, in the VIEWER's zone, by the
 * Check-In's own day: Today is the 7am → 7am block holding the next full hour (`checkInDays` on the
 * phones). So 01:00 tonight is `today`, and at 06:20 the next full hour is 7am and Today is the new
 * day.
 *
 * Only these two can occur: both Check-Ins cover at most the viewer's Today and Tomorrow, because
 * the viewer committed no later than now. A later day (a clock gone wrong) still reads `tomorrow`
 * rather than a word the copy does not have.
 */
export function meetDay(
  meetAt: Date,
  now: Date,
  zone: string,
): 'today' | 'tomorrow' {
  const p = localParts(now, zone);
  const intoHour = (p.minute * 60 + p.second) * 1000 + now.getMilliseconds();
  const nextFullHour = new Date(now.getTime() - intoHour + HOUR_MS);
  return checkInDayNumber(meetAt, zone) <= checkInDayNumber(nextFullHour, zone)
    ? 'today'
    : 'tomorrow';
}

/** The Essentials rows, in the ticket's order, each one a §1 field. */
export const ESSENTIAL_FIELDS = [
  'height',
  'gender',
  'orientation',
  'dating_language',
  'education',
  'religion',
  'politics',
] as const;

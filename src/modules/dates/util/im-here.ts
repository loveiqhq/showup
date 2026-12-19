import { createHash } from 'crypto';

import { DateStatus } from './date-lifecycle';
import { TIMEOUT_AFTER_MS } from './date-timeout';

/**
 * The pure rules of I'm here (Date 03, SHOWUP-211; spec R5, R7, R9, R10). No I/O: the service passes
 * rows, distances and clocks in, and `im-here.spec.ts` covers every edge.
 */

/** How an I'm here was stored (registry §52 `arrival_method`). Internal: never in a response. */
export enum ImHereMethod {
  /** The person's own tap, within 50 m, inside the window. */
  Gps = 'gps',
  /** A valid scan of the other person's code: both people. */
  Scan = 'scan',
  /** The other person tapped "{name} is here". */
  Partner = 'partner',
}

/** Where the I'm here tap started (registry §41 `arrival_entry`, 1.4.44; `wrapup` is retired). */
export enum ImHereEntry {
  /** The I'm here bar. */
  DateScreen = 'date_screen',
  /** I'm here on the other person's "{name} is here" card (frame N). */
  CoordinateCard = 'coordinate_card',
  /** The chat's I arrived chip. */
  ChatChip = 'chat_chip',
  /** Report a problem → "Tap I'm here first". */
  Report = 'report',
}

/** The viewer's I'm here: `none` until stored, `you` alone, `both` once the other is stored too. */
export const IM_HERE_STATES = ['none', 'you', 'both'] as const;
export type ImHereState = (typeof IM_HERE_STATES)[number];

/** Where the server's clock is against the window. */
export const IM_HERE_WINDOW_STATES = ['before', 'open', 'closed'] as const;
export type ImHereWindowState = (typeof IM_HERE_WINDOW_STATES)[number];

/** Why an I'm here request stored nothing; each is a 409 with this body `code` (R6). */
export type ImHereRefusal =
  | 'outside_window'
  | 'too_far'
  | 'not_active'
  | 'bad_code'
  | 'not_yet_here'
  /** The GPS fix reported an accuracy worse than 100 m (Date 03 addendum 1, 13 Dec 2026). */
  | 'inaccurate';

/** The window opens this many minutes before the latest agreed meet time ... */
export const OPENS_MINUTES_BEFORE = 10;
/** ... and closes this many minutes after it. */
export const CLOSES_MINUTES_AFTER = 30;
/** How far from the meeting point an I'm here may be, measured on the server. */
export const REACH_METRES = 50;
/**
 * A GPS fix that reports an accuracy worse than this is refused as `inaccurate`: with a 50 m reach a
 * fix that loose could put a person at the point from the next street, or turn them away from it.
 */
export const ACCURACY_LIMIT_METRES = 100;
/** A client clock further than this from the server's is ignored (8 Dec 2026). */
export const CLIENT_CLOCK_TOLERANCE_MS = 60_000;

const MINUTE = 60_000;

/** The I'm here window of a date: meet − 10 to meet + 30, both edges inclusive. */
export function imHereWindow(meetAt: Date): { opensAt: Date; closesAt: Date } {
  return {
    opensAt: new Date(meetAt.getTime() - OPENS_MINUTES_BEFORE * MINUTE),
    closesAt: new Date(meetAt.getTime() + CLOSES_MINUTES_AFTER * MINUTE),
  };
}

/** Whether `at` is inside the window (18:50:00 and 19:30:00 both count for a 19:00 date). */
export function isInWindow(meetAt: Date, at: Date): boolean {
  return windowStateAt(meetAt, at) === 'open';
}

/** Where `at` is against the window, for the payload's bar (before · open · closed). */
export function windowStateAt(meetAt: Date, at: Date): ImHereWindowState {
  const { opensAt, closesAt } = imHereWindow(meetAt);
  if (at.getTime() < opensAt.getTime()) return 'before';
  if (at.getTime() > closesAt.getTime()) return 'closed';
  return 'open';
}

/** The client's time when it is within 60 s of the server's (inclusive); otherwise null. */
export function trustedClientTime(
  clientAt: Date | null | undefined,
  serverNow: Date,
): Date | null {
  if (!clientAt || Number.isNaN(clientAt.getTime())) return null;
  const skew = Math.abs(clientAt.getTime() - serverNow.getTime());
  return skew <= CLIENT_CLOCK_TOLERANCE_MS ? clientAt : null;
}

/**
 * Whether a tap counts against the window (R7, 8 Dec 2026). The 60 s rule picks the tap's ONE time:
 * the client's when it is within 60 s of the server's, otherwise the server's. That time alone is
 * tested against meet − 10 … meet + 30. So a tap at 19:29:59 that reaches the server at 19:30:01
 * counts, a phone clock far off is ignored, and a trusted client time outside the window is refused
 * even when the server's clock is inside it.
 */
export function tapInWindow(
  meetAt: Date,
  clientAt: Date | null | undefined,
  serverNow: Date,
): boolean {
  const tapAt = trustedClientTime(clientAt, serverNow) ?? serverNow;
  return isInWindow(meetAt, tapAt);
}

/**
 * Whether a measured distance (PostGIS `ST_Distance` to the meeting point) is close enough: 50 m or
 * less. Null (no meeting point to measure from) or a non-finite value never is.
 */
export function withinReach(metres: number | null): boolean {
  return (
    metres !== null &&
    Number.isFinite(metres) &&
    metres >= 0 &&
    metres <= REACH_METRES
  );
}

/**
 * Why a GPS fix is refused, or null when it counts (Date 03 addendum 1). The accuracy is checked
 * BEFORE the distance, so a loose fix is never reported as `too_far`: the person is told to find a
 * better fix, not that they are somewhere they may not be. An absent accuracy is not refused (a
 * client that cannot report one is judged on the distance alone); exactly 100 m is allowed.
 */
export function gpsRefusal(
  accuracyM: number | null | undefined,
  metres: number | null,
): 'inaccurate' | 'too_far' | null {
  if (
    accuracyM !== null &&
    accuracyM !== undefined &&
    accuracyM > ACCURACY_LIMIT_METRES
  ) {
    return 'inaccurate';
  }
  return withinReach(metres) ? null : 'too_far';
}

/** The date's end for I'm here: meet + 2 h, the +2 h close (Date 09) and the code's expiry (R8). */
export function dateEndsAt(meetAt: Date): Date {
  return new Date(meetAt.getTime() + TIMEOUT_AFTER_MS);
}

/** A date I'm here may still act on: confirmed, and not yet at meet + 2 h. */
export function imHereActive(
  status: DateStatus,
  meetAt: Date,
  now: Date,
): boolean {
  return (
    status === DateStatus.Confirmed &&
    now.getTime() < dateEndsAt(meetAt).getTime()
  );
}

/**
 * A scan, and the code it reads, are possible from the window's opening on, and after + 30 until the
 * date ends (R7, proof rules §5). Before meet − 10 both are refused.
 */
export function scanOpen(meetAt: Date, now: Date): boolean {
  return now.getTime() >= imHereWindow(meetAt).opensAt.getTime();
}

/** One stored I'm here, as far as the state needs it: whose, met, and when it was stored. */
export interface ImHereRow {
  userId: string;
  met: boolean;
  createdAt: Date;
}

/**
 * The viewer's state from the date's stored rows: `none` (no row of their own), `you` (only theirs),
 * `both`. `met` is true once a scan or a "{name} is here" set it (both rows carry it).
 * `partnerHereAt` is when the OTHER person's I'm here was stored (frame N's time); null until then.
 */
export function imHereStateOf(
  rows: readonly ImHereRow[],
  viewerId: string,
  partnerId: string,
): {
  state: ImHereState;
  met: boolean;
  partnerHere: boolean;
  partnerHereAt: string | null;
} {
  const mine = rows.find((r) => r.userId === viewerId);
  const theirs = rows.find((r) => r.userId === partnerId);
  const state: ImHereState = !mine ? 'none' : theirs ? 'both' : 'you';
  return {
    state,
    met: Boolean(mine?.met || theirs?.met),
    partnerHere: Boolean(theirs),
    partnerHereAt: theirs ? theirs.createdAt.toISOString() : null,
  };
}

/**
 * Two DIFFERENT Match Mate questions for a date (R10), derived from the date id alone so both phones
 * and every re-read agree without storing anything: the first for `user_a`, the second for `user_b`.
 * The ids are sorted first, so the list's order does not matter. Null with fewer than two questions:
 * Q then shows no card (Date 10's rule, no list no card).
 */
export function iceBreakerPair(
  dateId: string,
  activeIds: readonly string[],
): [string, string] | null {
  const ids = [...new Set(activeIds)].sort();
  if (ids.length < 2) return null;
  const digest = createHash('sha256').update(dateId).digest();
  const first = digest.readUInt32BE(0) % ids.length;
  const step = 1 + (digest.readUInt32BE(4) % (ids.length - 1));
  return [ids[first], ids[(first + step) % ids.length]];
}

/** The `imHere` block of the Date screen's payload and of every I'm here answer (R5). */
export interface ImHereBlock {
  state: ImHereState;
  met: boolean;
  window: ImHereWindowState;
  opensAt: string;
  closesAt: string;
  partnerHere: boolean;
  partnerHereAt: string | null;
  iceBreakerId: string | null;
}

/**
 * Builds the viewer's block. Only these keys: never a method, a coordinate, a distance, an accuracy,
 * a code or the other person's id. The window is read on the server's clock.
 */
export function toImHere(src: {
  dateId: string;
  meetAt: Date;
  viewerId: string;
  userAId: string;
  userBId: string;
  rows: readonly ImHereRow[];
  iceBreakerIds: readonly string[];
  now: Date;
}): ImHereBlock {
  const viewerIsA = src.userAId === src.viewerId;
  const partnerId = viewerIsA ? src.userBId : src.userAId;
  const { state, met, partnerHere, partnerHereAt } = imHereStateOf(
    src.rows,
    src.viewerId,
    partnerId,
  );
  const { opensAt, closesAt } = imHereWindow(src.meetAt);
  const pair =
    state === 'both' ? iceBreakerPair(src.dateId, src.iceBreakerIds) : null;
  return {
    state,
    met,
    window: windowStateAt(src.meetAt, src.now),
    opensAt: opensAt.toISOString(),
    closesAt: closesAt.toISOString(),
    partnerHere,
    partnerHereAt,
    iceBreakerId: pair ? pair[viewerIsA ? 0 : 1] : null,
  };
}

/** One person an I'm here call stored, as `arrival_confirmed` reports it. */
export interface ConfirmedFact {
  userId: string;
  method: ImHereMethod;
  /** The other person had no I'm here when this one was stored. */
  isFirst: boolean;
  /** This one made both people confirmed. */
  bothConfirmed: boolean;
}

/**
 * The `arrival_confirmed` facts of one I'm here call (Date 03 tracking): one per person it STORED, in
 * the order stored (a scan stores the scanner, then the code owner). Who was here before the call is
 * the state after it minus what it stored. Each fact is judged against the rows at the moment it was
 * stored, so per date exactly one fact `is_first` and exactly one makes `both_confirmed`.
 */
export function confirmedFacts(src: {
  callerId: string;
  partnerId: string;
  stored: ReadonlyArray<{ userId: string; method: ImHereMethod }>;
  /** The caller's state after the call. */
  state: ImHereState;
  /** The other person has a row after the call. */
  partnerHere: boolean;
}): ConfirmedFact[] {
  const storedIds = new Set(src.stored.map((f) => f.userId));
  const here = new Set<string>();
  if (src.state !== 'none' && !storedIds.has(src.callerId)) {
    here.add(src.callerId);
  }
  if (src.partnerHere && !storedIds.has(src.partnerId)) {
    here.add(src.partnerId);
  }
  return src.stored.map((f) => {
    const otherHere = [...here].some((id) => id !== f.userId);
    here.add(f.userId);
    return {
      userId: f.userId,
      method: f.method,
      isFirst: !otherHere,
      bothConfirmed: otherHere,
    };
  });
}

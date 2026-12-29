/** Date 05 (SHOWUP-196, SHOWUP-221): the pure rules for changing a date's meet time. */

import type { ChangeStateDto } from '../dto/change.dto';

const MINUTE_MS = 60_000;

/**
 * A change can be suggested, and agreed, until this long before the meet time (R7). One cutoff for
 * every change rule: the proof rules (3) close changes at meet - 45 min, and the Date screen's pill
 * used to close earlier than the server did.
 */
export const CHANGE_CUTOFF_MINUTES = 45;

/** Counted from the BINDING time (the last agreed one, else the date's own), never the suggested one. */
export function changeDeadline(bindingAt: Date): Date {
  return new Date(bindingAt.getTime() - CHANGE_CUTOFF_MINUTES * MINUTE_MS);
}

/** True from the deadline on: `meet - 0:45` itself is already too late. */
export function cutoffPassed(bindingAt: Date, now: Date): boolean {
  return now.getTime() >= changeDeadline(bindingAt).getTime();
}

/** The kinds of place a stored place suggestion can hold: places can no longer change (SHOWUP-221). */
export const PLACE_TYPES = ['cafe', 'bar', 'restaurant'] as const;
export type PlaceType = (typeof PLACE_TYPES)[number];

/**
 * `change_allowed` (SHOWUP-221), the one value the Date screen's pill, the chat's chip and guide and the
 * Cancel my date sheet read: a later slot that still fits the 30-minute date, nobody with a stored
 * I'm here, and the clock before meet - 0:45. The phones never compute it. No change block: false.
 */
export function changeAllowedOf(
  change: ChangeStateDto | undefined,
  anyHere: boolean,
  meetAt: Date,
  now: Date,
): boolean {
  if (!change || anyHere || change.slots.length === 0) return false;
  return !cutoffPassed(meetAt, now);
}

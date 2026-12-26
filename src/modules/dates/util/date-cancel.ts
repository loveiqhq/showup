import { type RefusalCode } from './date-end';
import { DateStatus } from './date-lifecycle';

/**
 * Hours from `now` to the latest agreed meet time, two decimals; negative after it (Date 07, stored
 * as `hours_notice`). Stored for analysis only: no rule reads it, the penalty is the same at any time.
 */
export function hoursNotice(now: Date, meetAt: Date): number {
  const hours = (meetAt.getTime() - now.getTime()) / 3_600_000;
  return Math.round(hours * 100) / 100 || 0;
}

/** Where a cancel started (registry §55 `cancel_entry`). Date 11 owns the two call-off entries. */
export enum CancelEntry {
  CancelLink = 'cancel_link',
  CalloffCard = 'calloff_card',
  CalloffExpired = 'calloff_expired',
}

/** What a client may post: the link, or the declined call-off card (Date 11). `calloff_expired` is the server's alone. */
export const CLIENT_CANCEL_ENTRIES = [
  CancelEntry.CancelLink,
  CancelEntry.CalloffCard,
] as const;

/** The message the canceller must write (Date 07, 10 Dec 2026): trimmed length, in UTF-16 code units. */
export const CANCEL_MESSAGE_MIN = 20;
export const CANCEL_MESSAGE_MAX = 300;

/**
 * The first rule a cancel breaks, or null (R3). Only a `confirmed` date can be cancelled, so a second
 * or simultaneous cancel (or an end that won) is `date_not_active`; a person who has a stored I'm
 * here (Date 03) ends the date through Date 06 instead, so is `checked_in`; a person who suggested
 * a time or sent "I can't make it today" has lost the link for good, so is `cancel_link_gone`.
 */
export function cancelRefusal(input: {
  status: DateStatus;
  cancellerCheckedIn: boolean;
  linkGone: boolean;
}): RefusalCode | null {
  if (input.status !== DateStatus.Confirmed) return 'date_not_active';
  if (input.cancellerCheckedIn) return 'checked_in';
  if (input.linkGone) return 'cancel_link_gone';
  return null;
}

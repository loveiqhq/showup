import { EndReason } from '../../dates/util/date-end';
import { DateStatus } from '../../dates/util/date-lifecycle';

/**
 * Which review a person gets (registry section 47). The values are the registry's, verbatim and in
 * its order: the response DTO's enum is this list, so a client built from the OpenAPI document can
 * decode exactly these and nothing else. `unsafe` is RESERVED (parked) and never returned today.
 */
export const REVIEW_VARIANTS = [
  'normal',
  'claimed_no_show',
  'claimed_discomfort',
  'you_no_show',
  'uncomfortable',
  'unsafe',
] as const;
export type ReviewVariant = (typeof REVIEW_VARIANTS)[number];

/** A date as far as "which review does this person get" needs it. */
export interface ReviewVariantRow {
  userAId: string;
  userBId: string;
  status: DateStatus;
  endReason?: EndReason | null;
  endedById?: string | null;
  cancelledById?: string | null;
  /** Set by a Date 07 cancel; null on a cancel from before it. */
  penaltyPoints?: number | null;
}

/**
 * The review `viewerId` owes for this date, from how it ended and who they are in it (the epic's
 * table), or null when it carries none. The client never infers this (R5).
 *
 * - `met` and `timed_out`: `normal` for both.
 * - `partner_no_show`: the ender answers the normal review (a No for the partner is Review 02's
 *   waiting branch); the other person gets `claimed_no_show`.
 * - `uncomfortable`: the ender gets `uncomfortable`; the other person `claimed_discomfort`.
 * - A Date 07 cancel: the canceller gets `you_no_show`; the other person owes nothing.
 * - An end in the chat ("I can't make it today"): nothing for either.
 */
export function reviewVariantOf(
  row: ReviewVariantRow,
  viewerId: string,
): ReviewVariant | null {
  if (row.userAId !== viewerId && row.userBId !== viewerId) return null;
  if (row.status === DateStatus.Cancelled) {
    if (row.penaltyPoints == null || !row.cancelledById) return null;
    return row.cancelledById === viewerId ? 'you_no_show' : null;
  }
  if (row.status !== DateStatus.Ended && row.status !== DateStatus.TimedOut) {
    return null;
  }
  const byYou = row.endedById === viewerId;
  switch (row.endReason) {
    case EndReason.Met:
    case EndReason.TimedOut:
      return 'normal';
    case EndReason.PartnerNoShow:
      return byYou ? 'normal' : 'claimed_no_show';
    case EndReason.Uncomfortable:
      return byYou ? 'uncomfortable' : 'claimed_discomfort';
    default:
      return null;
  }
}

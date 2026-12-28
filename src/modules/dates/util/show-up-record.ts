import { EndReason } from './date-end';
import { DateStatus } from './date-lifecycle';

/** The record is the last 5 counted dates (proof rules §2, §8; Date 01 update R10). */
export const SHOW_UP_RECORD_SIZE = 5;

/** A date as far as one person's show-up record needs it. */
export interface RecordDateRow {
  status: DateStatus;
  userAId: string;
  userBId: string;
  /** The latest agreed meet time: the record is ordered by it. */
  scheduledAt: Date;
  cancelledById: string | null;
  /** Date 12: with `account_gone`, `endedById` is the account that is gone. */
  endReason?: EndReason | null;
  endedById?: string | null;
  endedAt?: Date | null;
  aConfirmedHappened: boolean;
  bConfirmedHappened: boolean;
  /** Everyone with a stored I'm here on this date (any method). */
  hereUserIds: readonly string[];
}

/**
 * Whether one finished date counts for `userId`, and whether they were confirmed at it. A stored
 * I'm here is a fact and stands whatever happened afterwards; otherwise the status decides.
 * A date still `confirmed` is not finished, so it never counts.
 */
export function dateRecordFor(
  row: RecordDateRow,
  userId: string,
): { counts: boolean; confirmed: boolean } {
  if (row.status === DateStatus.Confirmed) {
    return { counts: false, confirmed: false };
  }
  const gone = row.endReason === EndReason.AccountGone;
  // Date 12: the blocked or deleted account's own facts for that date are not used.
  if (gone && row.endedById === userId) {
    return { counts: false, confirmed: false };
  }
  // Date 12 A: the other account went before the meet time, so the date never happened: an early
  // I'm here (from meet - 10) does not count either (proof rules §8, "doesn't count for you").
  if (gone && row.endedAt && row.endedAt < row.scheduledAt) {
    return { counts: false, confirmed: false };
  }
  if (row.hereUserIds.includes(userId)) {
    return { counts: true, confirmed: true };
  }
  switch (row.status) {
    case DateStatus.Cancelled:
      // Only the canceller takes the miss; the other person was let down, not absent.
      return { counts: row.cancelledById === userId, confirmed: false };
    case DateStatus.EndedInChat:
    case DateStatus.CalledOff:
      // Called off together counts for neither (Date 11). Only an I'm here stored before the Agree
      // keeps its confirmed date, and that was decided above ("Your I'm here stays").
      return { counts: false, confirmed: false };
    case DateStatus.Ended:
    case DateStatus.TimedOut:
      // Never a miss when the other account went (Date 12): it was not this person's fault.
      return { counts: !gone, confirmed: false };
    case DateStatus.Completed:
    case DateStatus.NoShowReported:
    case DateStatus.Disputed: {
      // Legacy: the person's own flag.
      const mine =
        row.userAId === userId
          ? row.aConfirmedHappened
          : row.bConfirmedHappened;
      return { counts: true, confirmed: mine };
    }
    default:
      // A status this code does not know (a future one, a bad row) is no fact, so it is no record: no user claim, and
      // no guess, may cost anybody a counted date (proof rules §1).
      return { counts: false, confirmed: false };
  }
}

/** The newest 5 counted dates, newest meet time first; dates that do not count are skipped. */
export function showUpRecordOf(
  rows: readonly RecordDateRow[],
  userId: string,
): { confirmed: number; counted: number } {
  const recent = [...rows]
    .sort((a, b) => b.scheduledAt.getTime() - a.scheduledAt.getTime())
    .map((r) => dateRecordFor(r, userId))
    .filter((r) => r.counts)
    .slice(0, SHOW_UP_RECORD_SIZE);
  return {
    confirmed: recent.filter((r) => r.confirmed).length,
    counted: recent.length,
  };
}

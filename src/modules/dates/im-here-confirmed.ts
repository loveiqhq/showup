import type { EntityManager } from 'typeorm';

import { DateImHere } from './entities/date-im-here.entity';

/**
 * "Is this person confirmed?" (Date 03, SHOWUP-211; spec R3), the one question every reader of the
 * old arrival check-in now asks of `date_im_here`: a person is confirmed when they have a stored row,
 * whether by their own GPS tap, a scan of a code, or the other person's "{name} is here". A stored
 * row is a fact, never deleted or turned back, so the answer only ever moves from no to yes.
 *
 * Pass the manager of the transaction that holds the date's row lock, so the answer and the write
 * that depends on it (an end, a cancel, the +2 h close, a change) see the same rows.
 */
export async function confirmedUserIds(
  em: EntityManager,
  dateId: string,
): Promise<Set<string>> {
  const rows = await em.find(DateImHere, {
    where: { dateId },
    select: { userId: true },
  });
  return new Set(rows.map((r) => r.userId));
}

/** Whether either person of the date is confirmed (has a stored I'm here). */
export function anyConfirmed(
  em: EntityManager,
  dateId: string,
): Promise<boolean> {
  return em.exists(DateImHere, { where: { dateId } });
}

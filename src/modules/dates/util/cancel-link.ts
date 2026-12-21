import type { EntityManager } from 'typeorm';

import {
  ChangeKind,
  DateChangeSuggestion,
} from '../entities/date-change-suggestion.entity';
import { DateChatMessage } from '../entities/date-chat-message.entity';
import { ChatReason } from './pre-date-chat';

/**
 * Why the Date screen's Cancel my date link is gone for good (Date 01 update, R7): the viewer
 * suggested another time, or told the other person they can't make it today. From then on the way
 * out is calling it off together in the chat.
 */
export enum CancelLinkGoneCause {
  SuggestedTime = 'suggested_time',
  CantMakeIt = 'cant_make_it',
}

/** Both facts give `cant_make_it`: the stronger statement wins, as the reference checks it first. */
export function cancelLinkGoneCause(f: {
  suggestedTime: boolean;
  cantMakeIt: boolean;
}): CancelLinkGoneCause | null {
  if (f.cantMakeIt) return CancelLinkGoneCause.CantMakeIt;
  if (f.suggestedTime) return CancelLinkGoneCause.SuggestedTime;
  return null;
}

/** The viewer sent a time suggestion on this date, in any status or entry: their first one ends the link. */
export function sentTimeSuggestion(
  rows: ReadonlyArray<{ senderId: string; kind: ChangeKind }>,
  viewerId: string,
): boolean {
  return rows.some(
    (r) => r.senderId === viewerId && r.kind === ChangeKind.Time,
  );
}

/** The viewer sent "I can't make it today" in this date's chat. */
export function sentCantMakeIt(
  messages: ReadonlyArray<{ senderId: string; reason: string | null }>,
  viewerId: string,
): boolean {
  return messages.some(
    (m) => m.senderId === viewerId && m.reason === ChatReason.CantMakeIt,
  );
}

/**
 * The cause read from the database with the SAME predicates the Date screen uses (SHOWUP-214, R3):
 * the cancel route refuses with `cancel_link_gone` whatever the client sends, so it must never
 * disagree with the link the screen drew.
 */
export async function cancelLinkGoneCauseFor(
  em: EntityManager,
  dateId: string,
  viewerId: string,
): Promise<CancelLinkGoneCause | null> {
  const [suggestions, messages] = await Promise.all([
    em.find(DateChangeSuggestion, {
      where: { dateId, senderId: viewerId, kind: ChangeKind.Time },
      select: { senderId: true, kind: true },
    }),
    em.find(DateChatMessage, {
      where: { dateId, senderId: viewerId, reason: ChatReason.CantMakeIt },
      select: { senderId: true, reason: true },
    }),
  ]);
  return cancelLinkGoneCause({
    suggestedTime: sentTimeSuggestion(suggestions, viewerId),
    cantMakeIt: sentCantMakeIt(messages, viewerId),
  });
}

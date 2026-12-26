/** Date 11 (SHOWUP-215) vocabulary, shared by the DTOs, the service and the read. */

/** `POST /dates/:id/call-off/answer` `answer` (registry §56). */
export const CALL_OFF_ANSWERS = ['agree', 'keep'] as const;
export type CallOffAnswer = (typeof CALL_OFF_ANSWERS)[number];

/** `POST /dates/:id/call-off/answer` `entry` (registry §57): where it was answered. */
export const CALL_OFF_ANSWER_ENTRIES = ['chat', 'date_screen'] as const;
export type CallOffAnswerEntry = (typeof CALL_OFF_ANSWER_ENTRIES)[number];

/** `open` waits for an answer; `kept` means the other person answered Keep the date. */
export const CALL_OFF_STATUSES = ['open', 'kept'] as const;
export type CallOffStatus = (typeof CALL_OFF_STATUSES)[number];

/** Match again, a private answer per person (never readable by the other person). */
export const MATCH_AGAIN_ANSWERS = ['yes', 'no'] as const;
export type MatchAgainAnswer = (typeof MATCH_AGAIN_ANSWERS)[number];

/** Stable 409 `code`s of the call-off routes. */
export const CALL_OFF_REQUEST_REFUSALS = [
  'call_off_not_sender',
  'call_off_exists',
  'call_off_closed',
  'date_not_active',
] as const;
export const CALL_OFF_ANSWER_REFUSALS = [
  'call_off_not_found',
  'call_off_answered',
  'call_off_expired',
  'call_off_requester',
  'date_not_active',
] as const;
export const MATCH_AGAIN_REFUSALS = [
  'match_again_closed',
  'date_not_called_off',
] as const;

/** The refusal codes, one per stable `code` a 409 carries. */
export type CallOffRequestRefusal = (typeof CALL_OFF_REQUEST_REFUSALS)[number];
export type CallOffAnswerRefusal = (typeof CALL_OFF_ANSWER_REFUSALS)[number];
export type MatchAgainRefusal = (typeof MATCH_AGAIN_REFUSALS)[number];

/** What the rules read of a stored request. */
export interface CallOffFacts {
  requesterId: string;
  requestedAt: Date;
  deadline: Date;
  answer: CallOffAnswer | null;
  answeredAt: Date | null;
}

/**
 * The first rule a request breaks, or null. `meetAt` is the date's LATEST agreed meet time: the
 * deadline is "the agreed meet time", so it follows an agreed change. Order: the date is not on
 * (over already, or the other person got there first), not the sender of "I can't make it today",
 * a request exists (one per date, ever), from the meet time on.
 */
export function callOffRequestRefusal(i: {
  confirmed: boolean;
  isSender: boolean;
  exists: boolean;
  meetAt: Date;
  now: Date;
}): CallOffRequestRefusal | null {
  if (!i.confirmed) return 'date_not_active';
  if (!i.isSender) return 'call_off_not_sender';
  if (i.exists) return 'call_off_exists';
  if (i.now.getTime() >= i.meetAt.getTime()) return 'call_off_closed';
  return null;
}

/** The first rule an answer breaks, or null. Same ordering idea: the date, the request, who, answered, expired. */
export function callOffAnswerRefusal(i: {
  confirmed: boolean;
  request: Pick<CallOffFacts, 'requesterId' | 'answer'> | null;
  answererId: string;
  meetAt: Date;
  now: Date;
}): CallOffAnswerRefusal | null {
  if (!i.confirmed) return 'date_not_active';
  if (!i.request) return 'call_off_not_found';
  if (i.request.requesterId === i.answererId) return 'call_off_requester';
  if (i.request.answer !== null) return 'call_off_answered';
  if (i.now.getTime() >= i.meetAt.getTime()) return 'call_off_expired';
  return null;
}

/**
 * The request as `GET /me/date` shows it, or null. An agreed request is an outcome and an expired one
 * is a cancel, so only an open request before the meet time and a kept one are read.
 */
export function callOffViewOf(
  request: CallOffFacts | null,
  viewerId: string,
  meetAt: Date,
  now: Date,
): {
  requestedByYou: boolean;
  status: CallOffStatus;
  sentAt: string;
  deadline: string;
  answeredAt?: string;
} | null {
  if (!request || request.answer === 'agree') return null;
  const kept = request.answer === 'keep';
  if (!kept && now.getTime() >= meetAt.getTime()) return null;
  return {
    requestedByYou: request.requesterId === viewerId,
    status: kept ? 'kept' : 'open',
    sentAt: request.requestedAt.toISOString(),
    deadline: meetAt.toISOString(),
    ...(kept && request.answeredAt
      ? { answeredAt: request.answeredAt.toISOString() }
      : {}),
  };
}

/**
 * `canCallOff`: the viewer sent "I can't make it today" on this date, it is before the meet time, no
 * request exists (one per date, ever) and the date is confirmed (the Date screen only reads those).
 */
export function canCallOffNow(i: {
  cantMakeIt: boolean;
  requestExists: boolean;
  meetAt: Date;
  now: Date;
}): boolean {
  return (
    i.cantMakeIt && !i.requestExists && i.now.getTime() < i.meetAt.getTime()
  );
}

/** Only a mutual Yes lifts the Search block between the two: Yes + No, No + No and no answer all keep it. */
export function mutualYes(
  a: MatchAgainAnswer | null,
  b: MatchAgainAnswer | null,
): boolean {
  return a === 'yes' && b === 'yes';
}

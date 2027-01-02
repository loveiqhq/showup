/**
 * Date-lifecycle analytics events (Epic 11, Families K/M/N — SHOWUP-75). Pure builders so the event
 * names and property shapes are defined and tested in one place. These are SERVER events (the date
 * lifecycle lives on the backend), so the "server row is the one to count". No free text or PII ever
 * goes in the properties — cancellation reasons collapse to a boolean.
 */

export const DATE_CONFIRMED = 'date_confirmed';
export const DATE_COMPLETED = 'date_completed';
export const DATE_CANCELLED = 'date_cancelled';
export const COORDINATE_UNLOCKED = 'coordinate_unlocked';

export interface DateEventInput {
  id: string;
  venueId?: string | null;
}

export interface AnalyticsEventSpec {
  eventName: string;
  properties: Record<string, unknown>;
}

/** A date was auto-created (confirmed) for a new match. */
export function dateConfirmedEvent(date: DateEventInput): AnalyticsEventSpec {
  return {
    eventName: DATE_CONFIRMED,
    properties: { date_id: date.id, venue_attached: date.venueId != null },
  };
}

/** Both people confirmed the date happened. */
export function dateCompletedEvent(date: DateEventInput): AnalyticsEventSpec {
  return { eventName: DATE_COMPLETED, properties: { date_id: date.id } };
}

/**
 * A date was cancelled with Cancel my date (Date 07, SHOWUP-214; registry 1.4.50). Server-sent, once,
 * on success only. `entry` is §55, `note_chars` the trimmed length of the canceller's message (20-300)
 * and `partner_checked_in` whether the other person had a stored I'm here. The message itself is never
 * sent. `hours_notice` is to the latest agreed meet time (negative after it).
 */
export function dateCancelledEvent(input: {
  dateId: string;
  hoursNotice: number;
  entry: string;
  noteChars: number;
  partnerCheckedIn: boolean;
}): AnalyticsEventSpec {
  return {
    eventName: DATE_CANCELLED,
    properties: {
      date_id: input.dateId,
      hours_notice: input.hoursNotice,
      entry: input.entry,
      note_chars: input.noteChars,
      partner_checked_in: input.partnerCheckedIn,
    },
  };
}

/**
 * The Date screen's Coordinate card unlocked: meet − 1:30 (Date 01, SHOWUP-193; registry 1.4.32).
 * Server-sent, once per person per date -- never by the in-place A → B swap on the screen, which sends
 * nothing. `cause` is always `time`, from the unlock job: the registry's `arrival_check_in` (an early
 * opening by a committed check-in, 1.4.38) is never sent since I'm here replaced the check-in, which
 * never opens the chat (Date 03, 8 Dec 2026, R4).
 */
export function coordinateUnlockedEvent(
  minutesBeforeStart: number,
  cause: 'time',
): AnalyticsEventSpec {
  return {
    eventName: COORDINATE_UNLOCKED,
    properties: { minutes_before_start: minutesBeforeStart, cause },
  };
}

export const CALLOFF_REQUESTED = 'calloff_requested';
export const CALLOFF_ANSWERED = 'calloff_answered';
export const DATE_CALLED_OFF = 'date_called_off';
export const MATCH_AGAIN_ANSWERED = 'match_again_answered';

/**
 * `calloff_requested` (Date 11, taxonomy 1.4.42, server). Once per date, on the stored request only
 * (a refused write fires nothing). Whole minutes from the agreed meet time, positive before it.
 * Never the message, a place or the other person's id.
 */
export function calloffRequestedEvent(
  dateId: string,
  minutesBeforeStart: number,
): AnalyticsEventSpec {
  return {
    eventName: CALLOFF_REQUESTED,
    properties: { date_id: dateId, minutes_before_start: minutesBeforeStart },
  };
}

/**
 * `calloff_answered` (Date 11, server): once per request, on the stored answer. `answer` is §56,
 * `entry` §57. No answer by the meet time fires nothing here: the expiry's `date_cancelled` does.
 */
export function calloffAnsweredEvent(p: {
  dateId: string;
  answer: 'agree' | 'keep';
  entry: 'chat' | 'date_screen';
  minutesToDeadline: number;
}): AnalyticsEventSpec {
  return {
    eventName: CALLOFF_ANSWERED,
    properties: {
      date_id: p.dateId,
      answer: p.answer,
      entry: p.entry,
      minutes_to_deadline: p.minutesToDeadline,
    },
  };
}

/**
 * `date_called_off` (Date 11, server): once, on the Agree that committed. Both people's I'm here at
 * that moment (their check stands). Not `date_cancelled`, not `date_ended`.
 */
export function dateCalledOffEvent(p: {
  dateId: string;
  requesterCheckedIn: boolean;
  partnerCheckedIn: boolean;
  minutesBeforeStart: number;
}): AnalyticsEventSpec {
  return {
    eventName: DATE_CALLED_OFF,
    properties: {
      date_id: p.dateId,
      requester_checked_in: p.requesterCheckedIn,
      partner_checked_in: p.partnerCheckedIn,
      minutes_before_start: p.minutesBeforeStart,
    },
  };
}

/** `match_again_answered` (Date 11, server): once per person per date, with the answer that locked. */
export function matchAgainAnsweredEvent(
  dateId: string,
  answer: 'yes' | 'no',
): AnalyticsEventSpec {
  return {
    eventName: MATCH_AGAIN_ANSWERED,
    properties: { date_id: dateId, answer },
  };
}

export const ARRIVAL_CONFIRMED = 'arrival_confirmed';

/**
 * `arrival_confirmed` (Date 03, I'm here; RESPECIFIED taxonomy 1.4.38, registry 1.4.44; server). One
 * per person per date, when an I'm here was STORED for that person: `method` (§52) how; `entry` (§41)
 * where the tap started, for `gps` only (null otherwise); whole minutes from the latest agreed meet
 * time (negative before it); `is_first` when the other person had no I'm here yet; `both_confirmed`
 * when this makes both confirmed; `met` when they met for a fact (a scan or "{name} is here"). A scan
 * fires it for both people, "{name} is here" for the confirmed person. Never a coordinate, an
 * accuracy, a distance, the code or the other person's id. Matching reads "date happened" from
 * `both_confirmed`.
 */
export function arrivalConfirmedEvent(p: {
  dateId: string;
  method: 'gps' | 'scan' | 'partner';
  entry: string | null;
  minutesVsStart: number;
  isFirst: boolean;
  bothConfirmed: boolean;
  met: boolean;
}): AnalyticsEventSpec {
  return {
    eventName: ARRIVAL_CONFIRMED,
    properties: {
      date_id: p.dateId,
      method: p.method,
      entry: p.method === 'gps' ? p.entry : null,
      minutes_vs_start: p.minutesVsStart,
      is_first: p.isFirst,
      both_confirmed: p.bothConfirmed,
      met: p.met,
    },
  };
}

export const CHANGE_SUGGESTED = 'change_suggested';
export const CHANGE_AGREED = 'change_agreed';
export const CHANGE_KEPT = 'change_kept';
export const CHANGE_EXPIRED = 'change_expired';

/**
 * `change_suggested` (Date 05, server). On the accepted write only; the binding time does not change.
 * `kind` is always `time` since places stopped changing (taxonomy 1.4.45). `offset_min` is the suggested
 * minus the binding time, always > 0.
 */
export function changeSuggestedEvent(p: {
  dateId: string;
  suggestionId: string;
  entry: string;
  replaces: 'none' | 'own' | 'theirs';
  offsetMin: number;
  minutesToDeadline: number;
  minutesBeforeStart: number;
}): AnalyticsEventSpec {
  return {
    eventName: CHANGE_SUGGESTED,
    properties: {
      date_id: p.dateId,
      suggestion_id: p.suggestionId,
      kind: 'time',
      entry: p.entry,
      replaces: p.replaces,
      offset_min: p.offsetMin,
      minutes_to_deadline: p.minutesToDeadline,
      minutes_before_start: p.minutesBeforeStart,
    },
  };
}

/** `change_agreed`: `I agree` accepted. A tap the server rejects fires nothing. */
export function changeAgreedEvent(p: {
  dateId: string;
  suggestionId: string;
  surface: 'coordinate_card' | 'thread';
  secondsSinceSuggested: number;
  minutesToDeadline: number;
}): AnalyticsEventSpec {
  return {
    eventName: CHANGE_AGREED,
    properties: {
      date_id: p.dateId,
      suggestion_id: p.suggestionId,
      kind: 'time',
      surface: p.surface,
      seconds_since_suggested: p.secondsSinceSuggested,
      minutes_to_deadline: p.minutesToDeadline,
    },
  };
}

/** `change_kept` (taxonomy 1.4.45): `Keep the original` accepted. A tap the server rejects fires nothing. */
export function changeKeptEvent(p: {
  dateId: string;
  suggestionId: string;
  secondsSinceSuggested: number;
  minutesToDeadline: number;
}): AnalyticsEventSpec {
  return {
    eventName: CHANGE_KEPT,
    properties: {
      date_id: p.dateId,
      suggestion_id: p.suggestionId,
      kind: 'time',
      seconds_since_suggested: p.secondsSinceSuggested,
      minutes_to_deadline: p.minutesToDeadline,
    },
  };
}

/** `change_expired`: the expiry job found it still pending at meet - 0:45. A replaced or kept one never expires. */
export function changeExpiredEvent(
  dateId: string,
  suggestionId: string,
): AnalyticsEventSpec {
  return {
    eventName: CHANGE_EXPIRED,
    properties: { date_id: dateId, suggestion_id: suggestionId, kind: 'time' },
  };
}

export const DATE_ENDED = 'date_ended';
export const PROBLEM_STAY_FLAGGED = 'problem_stay_flagged';

/**
 * `date_ended` (Date 06, registry 1.4.36, server). Once, on a successful end only: how it ended (§43),
 * where it started (§45), how many of the two were confirmed -- a stored I'm here, Date 03 -- (`checked_in_count`,
 * every end, 1.4.40), each person's own flag (a Date 06 end only), and whole minutes from the
 * latest agreed meet time (negative before it). Never a coordinate, a place or free text.
 */
export function dateEndedEvent(p: {
  dateId: string;
  endReason: string;
  entry: string;
  checkedInCount: number;
  enderCheckedIn?: boolean;
  partnerCheckedIn?: boolean;
  metConfirmed?: boolean;
  minutesVsStart: number;
}): AnalyticsEventSpec {
  const properties: Record<string, unknown> = {
    date_id: p.dateId,
    end_reason: p.endReason,
    entry: p.entry,
    checked_in_count: p.checkedInCount,
  };
  // The per-person flags exist only for a person's own end (Date 06); the +2 h switch has no ender.
  if (p.enderCheckedIn !== undefined) {
    properties.ender_checked_in = p.enderCheckedIn;
  }
  if (p.partnerCheckedIn !== undefined) {
    properties.partner_checked_in = p.partnerCheckedIn;
  }
  if (p.metConfirmed !== undefined) {
    properties.met_confirmed = p.metConfirmed;
  }
  properties.minutes_vs_start = p.minutesVsStart;
  return { eventName: DATE_ENDED, properties };
}

/** `problem_stay_flagged` (Date 06, server): one per "Stay for now" tap, each stored as a flag row. */
export function problemStayFlaggedEvent(
  dateId: string,
  minutesVsStart: number,
): AnalyticsEventSpec {
  return {
    eventName: PROBLEM_STAY_FLAGGED,
    properties: { date_id: dateId, minutes_vs_start: minutesVsStart },
  };
}

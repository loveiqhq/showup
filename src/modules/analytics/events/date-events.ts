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
export const DATE_ENDED_IN_CHAT = 'date_ended_in_chat';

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

/**
 * `date_ended_in_chat` (Date 02, registry 1.4.33, server). Sent once, when either person ends the date
 * from the chat after an "I can't make it today" message: who sent that message, seen from the one who
 * ended it, and the minutes to the latest agreed meet time (negative after it). Never `date_cancelled`.
 */
export function dateEndedInChatEvent(
  dateId: string,
  cantMakeItFrom: 'self' | 'match',
  minutesBeforeStart: number,
): AnalyticsEventSpec {
  return {
    eventName: DATE_ENDED_IN_CHAT,
    properties: {
      date_id: dateId,
      cant_make_it_from: cantMakeItFrom,
      minutes_before_start: minutesBeforeStart,
    },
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
export const CHANGE_EXPIRED = 'change_expired';

/**
 * `change_suggested` (Date 05, registry 1.4.28, server). On the accepted write only; the binding
 * values do not change. `offset_min` is time only (suggested minus the binding time, always > 0),
 * `from_search` place only; the other kind's field is null. Never a place name, address, coordinate
 * or distance.
 */
export function changeSuggestedEvent(p: {
  dateId: string;
  suggestionId: string;
  kind: 'time' | 'place';
  entry: string;
  replaces: 'none' | 'own' | 'theirs';
  offsetMin: number | null;
  fromSearch: boolean | null;
  minutesToDeadline: number;
  minutesBeforeStart: number;
}): AnalyticsEventSpec {
  return {
    eventName: CHANGE_SUGGESTED,
    properties: {
      date_id: p.dateId,
      suggestion_id: p.suggestionId,
      kind: p.kind,
      entry: p.entry,
      replaces: p.replaces,
      offset_min: p.offsetMin,
      from_search: p.fromSearch,
      minutes_to_deadline: p.minutesToDeadline,
      minutes_before_start: p.minutesBeforeStart,
    },
  };
}

/** `change_agreed`: `I agree` accepted. A tap the server rejects fires nothing. */
export function changeAgreedEvent(p: {
  dateId: string;
  suggestionId: string;
  kind: 'time' | 'place';
  surface: 'coordinate_card' | 'thread';
  secondsSinceSuggested: number;
  minutesToDeadline: number;
}): AnalyticsEventSpec {
  return {
    eventName: CHANGE_AGREED,
    properties: {
      date_id: p.dateId,
      suggestion_id: p.suggestionId,
      kind: p.kind,
      surface: p.surface,
      seconds_since_suggested: p.secondsSinceSuggested,
      minutes_to_deadline: p.minutesToDeadline,
    },
  };
}

/** `change_expired`: the expiry job found it still pending at meet - 0:45. A replaced one never expires. */
export function changeExpiredEvent(
  dateId: string,
  suggestionId: string,
  kind: 'time' | 'place',
): AnalyticsEventSpec {
  return {
    eventName: CHANGE_EXPIRED,
    properties: { date_id: dateId, suggestion_id: suggestionId, kind },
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

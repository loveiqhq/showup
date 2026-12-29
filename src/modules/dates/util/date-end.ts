import { DateStatus } from './date-lifecycle';
import { ImHereMethod } from './im-here';

/** How one person ended the date from a Date 06 path (registry §43 `date_end_reason`). */
export enum EndReason {
  Met = 'met',
  PartnerNoShow = 'partner_no_show',
  Uncomfortable = 'uncomfortable',
  /** Set by the +2 h switch (Date 09), never by a client. */
  TimedOut = 'timed_out',
  /** Set by the server when the other account is blocked or deleted (Date 12), never by a client. */
  AccountGone = 'account_gone',
}

/** Where an end started (registry §45 `end_entry`). */
export enum EndEntry {
  EndDateBar = 'end_date_bar',
  /** Legacy rows only (retired 9 Dec 2026, SHOWUP-213): the Postgres enum still holds it, no client may send it. */
  CheckinBarLink = 'checkin_bar_link',
  Report = 'report',
  /** Set by the +2 h switch (Date 09), never by a client. */
  AutoSwitch = 'auto_switch',
  /** Set by the server when an account is blocked or deleted (Date 12), never by a client. */
  AccountClosed = 'account_closed',
}

/** What a client may post to `POST /dates/:id/end`: the three Date 06 values, never the system's. */
export const CLIENT_END_REASONS = [
  EndReason.Met,
  EndReason.PartnerNoShow,
  EndReason.Uncomfortable,
] as const;
export const CLIENT_END_ENTRIES = [
  EndEntry.EndDateBar,
  EndEntry.Report,
] as const;

/**
 * The screen the match lands on after a Date 06 end (Date 08, frames A to E) a timed-out date (Date 09)
 * or a date whose other account is gone (Date 12).
 * A `ended_not_confirmed`, B `ended_didnt_find`, C `ended_met`, D `confirmed_you`, E `ended_uncomfortable`.
 */
export type PartnerScreen =
  | 'ended_not_confirmed'
  | 'ended_didnt_find'
  | 'ended_met'
  | 'confirmed_you'
  | 'ended_uncomfortable'
  | 'date_timed_out'
  | 'date_partner_account_gone';

/** Why an end is refused; each is answered as a 409 with this body `code`. */
export type RefusalCode =
  | 'date_not_active'
  | 'before_meet'
  | 'before_no_show_time'
  | 'met_for_a_fact'
  | 'not_checked_in'
  | 'checked_in'
  | 'cancel_link_gone';

/**
 * Whether Date 06's end and discomfort routes and Date 07's cancel are on (R1). `flag` is the
 * `DATE_ENDS_ENABLED` variable: `true` / `false` win when set; unset means on everywhere, production
 * included (Esma, 22 Nov 2026: shown before flow 10 and Date 08 exist, an end lands on Search until
 * then). `false` is the one way to hide them.
 */
export function dateEndsEnabled(env: {
  flag?: string;
  nodeEnv?: string;
}): boolean {
  const flag = env.flag?.trim().toLowerCase();
  if (flag === 'true') return true;
  if (flag === 'false') return false;
  return true;
}

/**
 * The match's Date 08 screen, from the facts at the moment of the end (14 Dec 2026), never from a
 * claim. "You" is the match of the ender. `viewerCheckedIn` is the viewer's own I'm here BEFORE the
 * end (`partner_checked_in`), `viewerMethod` its method, and `confirmedByThisEnd` says the end itself
 * inserted it (Yes, we met / Head out now confirm the other person), so it does not count as before.
 */
export function partnerScreenFor(input: {
  reason: EndReason;
  viewerCheckedIn: boolean | null | undefined;
  viewerMethod: ImHereMethod | null | undefined;
  confirmedByThisEnd: boolean | null | undefined;
}): PartnerScreen {
  switch (input.reason) {
    case EndReason.PartnerNoShow:
      return input.viewerCheckedIn === true
        ? 'ended_didnt_find'
        : 'ended_not_confirmed';
    case EndReason.Met:
      return input.viewerCheckedIn === true &&
        input.viewerMethod === ImHereMethod.Partner &&
        input.confirmedByThisEnd !== true
        ? 'confirmed_you'
        : 'ended_met';
    case EndReason.Uncomfortable:
      return 'ended_uncomfortable';
    case EndReason.TimedOut:
      return 'date_timed_out';
    case EndReason.AccountGone:
      return 'date_partner_account_gone';
  }
}

/** A no-show may be reported this long after the agreed meet time (proof rules §6, 6 Dec 2026). */
export const NO_SHOW_AFTER_MS = 10 * 60_000;

/**
 * The first rule an end breaks, or null (SHOWUP-213, R5). Order: the date must still be confirmed;
 * EVERY end needs the ender's own I'm here (proof rules §6; being confirmed by the other person counts);
 * then the reason's own rule. `met` waits for the meet time. `partner_no_show` is never allowed once
 * the two met for a fact (`met`: any I'm here row with met = true), and waits for meet + 10 min.
 * `uncomfortable` is not held to the clock: leaving is allowed as soon as you are there.
 */
export function endRefusal(input: {
  status: DateStatus;
  now: Date;
  meetAt: Date;
  reason: EndReason;
  enderCheckedIn: boolean;
  met: boolean;
}): RefusalCode | null {
  if (input.status !== DateStatus.Confirmed) return 'date_not_active';
  if (!input.enderCheckedIn) return 'not_checked_in';
  const sinceMeet = input.now.getTime() - input.meetAt.getTime();
  if (input.reason === EndReason.Met && sinceMeet < 0) return 'before_meet';
  if (input.reason === EndReason.PartnerNoShow) {
    if (input.met) return 'met_for_a_fact';
    if (sinceMeet < NO_SHOW_AFTER_MS) return 'before_no_show_time';
  }
  return null;
}

/**
 * Whole minutes from the latest agreed meet time to `now`, rounded toward zero: negative before it
 * (family N's `minutes_vs_start`).
 */
export function minutesVsStart(meetAt: Date, now: Date): number {
  return Math.trunc((now.getTime() - meetAt.getTime()) / 60_000) || 0;
}

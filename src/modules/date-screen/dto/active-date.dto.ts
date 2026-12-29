import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';

import { ChangePendingDto, ChangeStateDto } from '../../dates/dto/change.dto';
import { ImHereDto } from '../../dates/dto/im-here.dto';
import {
  CALL_OFF_STATUSES,
  type CallOffStatus,
  MATCH_AGAIN_ANSWERS,
  type MatchAgainAnswer,
} from '../../dates/util/call-off';
import { CancelLinkGoneCause } from '../../dates/util/cancel-link';
import { EndCase } from '../../dates/util/date-close';
import { CancelEntry } from '../../dates/util/date-cancel';
import { ChatReason } from '../../dates/util/pre-date-chat';

/** Why a date is over, as the viewer's ended outcome reports it (R3). `cancelled` is Date 07's; `called_off` is Date 11's. */
export const ENDED_REASONS = [
  'chat',
  'cancelled',
  'called_off',
  'met',
  'partner_no_show',
  'uncomfortable',
  'timed_out',
  'account_gone',
] as const;
export type EndedReason = (typeof ENDED_REASONS)[number];

/** The Date 08 screen (A to E) the match of a Date 06 end lands on, Date 09's `date_timed_out` or Date 12's `date_partner_account_gone`. */
export const PARTNER_SCREENS = [
  'ended_not_confirmed',
  'ended_didnt_find',
  'ended_met',
  'confirmed_you',
  'ended_uncomfortable',
  'date_timed_out',
  'date_partner_account_gone',
] as const;
export type PartnerScreenName = (typeof PARTNER_SCREENS)[number];

/** The agreed meeting place. `address` is absent for a venue stored without one. */
export class DatePlaceDto {
  @ApiProperty({ example: 'Cafe Krone' })
  name: string;

  @ApiPropertyOptional({ example: 'Oranienstrasse 42, Kreuzberg' })
  address?: string;
}

/** A person's show-up record: how many of their last `counted` (at most 5) counted dates they were confirmed at. */
export class ShowUpRecordDto {
  @ApiProperty({ type: 'integer', minimum: 0, maximum: 5 })
  confirmed: number;

  @ApiProperty({
    type: 'integer',
    minimum: 0,
    maximum: 5,
    description: '0 means New: no counted date yet',
  })
  counted: number;
}

/**
 * The person the viewer is meeting, as far as the Date screen shows them. A hidden age, an unknown
 * district or distance, and a missing photo have no key: no key, no text on the screen.
 */
export class DateMatchDto {
  @ApiProperty()
  userId: string;

  @ApiProperty({ description: 'First name, as Search sends it' })
  name: string;

  @ApiPropertyOptional({ type: 'integer' })
  age?: number;

  @ApiPropertyOptional({ description: "Their Check-In's district" })
  district?: string;

  @ApiPropertyOptional({
    type: 'integer',
    description:
      'Whole km, 0 meaning under 1 km -- rounded as Search rounds it; never the exact distance',
  })
  distanceKm?: number;

  @ApiPropertyOptional({ description: 'Their first photo that may be shown' })
  photoUrl?: string;

  @ApiProperty({
    type: 'integer',
    description:
      'Dates both people confirmed happened (ShowUpCount). Never a rate',
  })
  attendedCount: number;

  @ApiProperty({
    type: ShowUpRecordDto,
    description:
      'Their last 5 counted dates (proof rules §2, §8), newest meet time first. Replaces attendedCount on the Date screen.',
  })
  showUp: ShowUpRecordDto;
}

/**
 * The call-off request of this date (Date 11): one per date, ever. An agreed request is no longer
 * an active date (it is a `called_off` outcome) and an expired one is a cancel outcome, so only
 * `open` and `kept` are read here.
 */
export class DateCallOffDto {
  @ApiProperty({
    description:
      'The viewer sent the request (A/B/F/I) rather than received it (D/E)',
  })
  requestedByYou: boolean;

  @ApiProperty({
    enum: CALL_OFF_STATUSES,
    enumName: 'CallOffStatus',
    description:
      '`open` waits for an answer; `kept` means the other person answered Keep the date',
  })
  status: CallOffStatus;

  @ApiProperty({ format: 'date-time' })
  sentAt: string;

  @ApiProperty({
    format: 'date-time',
    description:
      'The live agreed meet time: it moves with an agreed time change. No answer by then counts as the requester’s cancel',
  })
  deadline: string;

  @ApiPropertyOptional({
    format: 'date-time',
    description:
      'When the other person answered Keep the date; set with `kept`',
  })
  answeredAt?: string;
}

/** Both §30 motivations. The app shows the intent line only when they are equal. */
export class DateMotivationsDto {
  @ApiProperty({ type: String, nullable: true })
  you: string | null;

  @ApiProperty({ type: String, nullable: true })
  them: string | null;
}

/** The newest unread message from the match, and how many are unread. */
export class DateUnreadDto {
  @ApiProperty({ type: 'integer', minimum: 1 })
  count: number;

  /** Null when the newest unread message was typed with no chip selected (Date 02). */
  @ApiProperty({ enum: ChatReason, enumName: 'ChatReason', nullable: true })
  reason: ChatReason | null;

  @ApiProperty({ type: String, nullable: true })
  body: string | null;

  @ApiProperty({ format: 'date-time' })
  sentAt: string;
}

/**
 * `GET /me/date`: everything the Date screen (Date 01, SHOWUP-193) renders.
 *
 * TIME AND PLACE ARE THE LATEST AGREED VALUES. Today that is the date row itself; Date 05 adds
 * suggestions, which never replace these until agreed.
 */
export class ActiveDateDto {
  @ApiProperty()
  id: string;

  @ApiProperty({
    format: 'date-time',
    description: 'The latest agreed meet time',
  })
  meetAt: string;

  @ApiProperty({
    enum: ['today', 'tomorrow'],
    description:
      "In the viewer's time zone, by the Check-In's 7am day (as Search)",
  })
  meetDay: 'today' | 'tomorrow';

  @ApiProperty({
    format: 'date-time',
    description: 'meetAt - 90 minutes: when Coordinate opens',
  })
  unlockAt: string;

  @ApiProperty({
    description:
      'True from unlockAt on (the chat opens at meet - 1:30 and only then; an I’m here never opens it early)',
  })
  coordinateOpen: boolean;

  @ApiProperty({ type: DatePlaceDto, nullable: true })
  place: DatePlaceDto | null;

  @ApiProperty({ type: DateMatchDto })
  match: DateMatchDto;

  @ApiProperty({ type: DateMotivationsDto })
  motivations: DateMotivationsDto;

  @ApiProperty({
    type: [String],
    description: '§31 vibes both people chose, in the match’s order',
  })
  sharedVibes: string[];

  @ApiProperty({
    type: [String],
    description: 'Interest tags both people have, in the match’s order',
  })
  sharedInterests: string[];

  @ApiProperty({ type: DateUnreadDto, nullable: true })
  unread: DateUnreadDto | null;

  @ApiProperty({
    description:
      'The viewer has opened the chat past its tutorial on this date (Date 02); false shows the tutorial',
  })
  chatTutorialSeen: boolean;

  @ApiProperty({
    type: ImHereDto,
    description:
      "Date 03: the viewer's I'm here -- state, met, the window and whether (and since when) the other person is here. Never a method, a place, a distance or an id.",
  })
  imHere: ImHereDto;

  @ApiPropertyOptional({
    type: ChangeStateDto,
    description:
      'Date 05: the change-time state -- cutoff, the time slots, the original after an agreed change, and the open suggestion. `changeAllowed` says whether one can be made. Absent from servers before Date 05.',
  })
  change?: ChangeStateDto;

  @ApiProperty({
    description:
      'Date 06 / 07: the end and cancel routes are on (DATE_ENDS_ENABLED). Off, the app renders no End date, Cancel or Report entry.',
  })
  endsEnabled: boolean;

  @ApiProperty({
    description:
      '`change_allowed`, the one value the Change meet time pill, the chat chip, the cancel guide and the Cancel my date sheet read -- before meet - 0:45, a later slot exists, and neither person has a stored I’m here. False from a server with no change block.',
  })
  changeAllowed: boolean;

  @ApiProperty({
    description:
      'Date 01 update: the viewer suggested another time or told the other person they cannot make it, so Cancel my date is gone for good (read on every open)',
  })
  cancelLinkGone: boolean;

  @ApiProperty({
    enum: CancelLinkGoneCause,
    enumName: 'CancelLinkGoneCause',
    nullable: true,
    description:
      '`cant_make_it` wins when both happened; null while the link is there',
  })
  cancelLinkGoneCause: CancelLinkGoneCause | null;

  @ApiPropertyOptional({
    type: DateCallOffDto,
    nullable: true,
    description:
      'Date 11: the call-off request of this date, from either side, while it is `open` or `kept`. Null or absent when there is none.',
  })
  callOff?: DateCallOffDto | null;

  @ApiPropertyOptional({
    description:
      'Date 11: the viewer may ask to call the date off together now -- they sent "I can\'t make it today" on this date, it is before the meet time, no request exists and the date is confirmed. Absent from servers before SHOWUP-215 (read as false).',
  })
  canCallOff?: boolean;

  @ApiPropertyOptional({
    type: ChangePendingDto,
    nullable: true,
    description:
      "Date 05: the match's open suggestion, for the hoisted request card; null when there is none",
  })
  changeRequest?: ChangePendingDto | null;
}

/**
 * A date that is over, still to be shown to the viewer, until they mark it seen. `reason` says how:
 * `chat` is Date 02's G "You ended the date" when `endedByYou`, otherwise H "{name} had to cancel the
 * date"; `met`, `partner_no_show` and `uncomfortable` are Date 06 ends, and `partnerScreen` names the
 * Date 08 screen for the match of one; `cancelled` is Date 07's.
 */
export class EndedOutcomeDto {
  @ApiProperty()
  dateId: string;

  @ApiProperty({ description: "The other person's first name" })
  name: string;

  @ApiProperty()
  endedByYou: boolean;

  @ApiProperty({ enum: ENDED_REASONS, enumName: 'EndedReason' })
  reason: EndedReason;

  @ApiPropertyOptional({
    enum: PARTNER_SCREENS,
    enumName: 'PartnerScreen',
    description:
      "Set for the match of a Date 06 end (Date 08's screen) and for both people of a timed-out date (Date 09's `date_timed_out`) and for the person left on a date whose other account is gone (Date 12's `date_partner_account_gone`), picked from both people's facts at the moment of the end (end_reason, and whether and how the viewer had tapped I'm here), not from `end_reason` alone",
  })
  partnerScreen?: PartnerScreenName;

  @ApiPropertyOptional({
    description:
      "Set with `partnerScreen` for a Date 06 end: the two met for a fact when the date ended (`end_met_confirmed`). Flow 10 uses it to pick frame C's review.",
  })
  metConfirmed?: boolean;

  @ApiPropertyOptional({
    enum: EndCase,
    enumName: 'EndCase',
    description:
      "Set when the server closed the date: what it is for the viewer, fixed at the close. Reason `timed_out` (Date 09): `met` (A) | `both` (B) | `you` (C, only the viewer tapped I'm here) | `other` (D, only the other person did) | `none` (E). Reason `account_gone` (Date 12): `gone_before_meet` (A) | `gone_here` (B) | `gone_not_here` (C).",
  })
  endCase?: EndCase;

  @ApiPropertyOptional({
    description:
      'Set with `endCase`: the viewer owes a review (Date 09 A to C). Flow 10 opens it; never true for D, E or an `account_gone` date.',
  })
  reviewPending?: boolean;

  @ApiPropertyOptional({
    description:
      "The other person's first photo that may be shown, for G or H drawn without the date held -- at the next launch",
  })
  photoUrl?: string;

  @ApiPropertyOptional({
    description:
      'ISO 8601: the latest agreed meet time of the date that ended. Set on every outcome the read returns.',
  })
  meetAt?: string;

  @ApiPropertyOptional({
    description:
      "Date 07, reason `cancelled` with `endedByYou` false only: the canceller's message, trimmed. Never set for the canceller. Absent when none is stored (a cancel from before the message, or the canceller deleted the account).",
  })
  cancelMessage?: string;

  @ApiPropertyOptional({
    description:
      "Date 07, reason `cancelled` with `endedByYou` false only: the viewer had a stored I'm here when the date was cancelled. Picks H over G. Date 11, reason `called_off` (both people): the viewer had a stored I'm here at the Agree (K over J).",
  })
  youWereHere?: boolean;

  @ApiPropertyOptional({
    enum: MATCH_AGAIN_ANSWERS,
    enumName: 'MatchAgainAnswer',
    description:
      "Open to matching again (Date 11). On a `called_off` outcome it is the viewer's own stored answer, so the toggle survives process death; never the other person's.",
  })
  matchAgain?: MatchAgainAnswer;

  @ApiPropertyOptional({
    enum: CancelEntry,
    // Its own name: `CancelEntry` is the cancel body's, which lists only what a client may send, and the
    // two share one schema when named alike -- `calloff_expired` would then fail to decode in both apps.
    enumName: 'CancelOutcomeEntry',
    description:
      'Date 11, reason `cancelled`: where the cancel started. `calloff_expired` with `endedByYou` is frame L; `cancel_link` and `calloff_card` are Date 07 outcomes.',
  })
  cancelEntry?: CancelEntry;
}

/**
 * The reply to `GET /me/date`: `date` is null when the viewer has no active date. A body rather
 * than an empty 204, as the Check-In read's `active` flag is, so both generated clients read one
 * shape.
 */
export class ActiveDateResponseDto {
  @ApiProperty({ type: ActiveDateDto, nullable: true })
  date: ActiveDateDto | null;

  @ApiProperty({
    type: EndedOutcomeDto,
    nullable: true,
    description:
      'With no active date: an ended outcome the viewer has not yet seen (any reason, R3)',
  })
  ended: EndedOutcomeDto | null;
}

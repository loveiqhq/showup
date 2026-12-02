import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';

import { ChangePendingDto, ChangeStateDto } from '../../dates/dto/change.dto';
import { ChatReason } from '../../dates/util/pre-date-chat';
import {
  REVIEW_VARIANTS,
  type ReviewVariant,
} from '../../reviews/util/review-variant';

/** Why a date is over, as the viewer's ended outcome reports it (R3). `cancelled` is Date 07's. */
export const ENDED_REASONS = [
  'chat',
  'cancelled',
  'met',
  'partner_no_show',
  'uncomfortable',
  'timed_out',
] as const;
export type EndedReason = (typeof ENDED_REASONS)[number];

/** The Date 08 screen the match of a Date 06 end lands on (from `end_reason` alone). */
export const PARTNER_SCREENS = [
  'date_closed_positive',
  'you_no_showed',
  'date_ended_discomfort',
  'date_timed_out',
] as const;
export type PartnerScreenName = (typeof PARTNER_SCREENS)[number];

/** The agreed meeting place. `address` is absent for a venue stored without one. */
export class DatePlaceDto {
  @ApiProperty({ example: 'Cafe Krone' })
  name: string;

  @ApiPropertyOptional({ example: 'Oranienstrasse 42, Kreuzberg' })
  address?: string;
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

/** The match's arrival (Date 03): the time they tapped, never a place. */
export class DateArrivalDto {
  @ApiProperty({ format: 'date-time' })
  checkedInAt: string;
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
      "True from unlockAt on, or once either person's arrival check-in is committed (Date 03, 16 Nov 2026).",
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
      "True once the viewer's own arrival check-in is committed (Close); one not yet committed is still private",
  })
  checkedIn: boolean;

  @ApiProperty({
    type: DateArrivalDto,
    nullable: true,
    description:
      "The match's committed arrival; null before it, and once the viewer has read the chat after it",
  })
  arrival: DateArrivalDto | null;

  @ApiProperty({
    description:
      'The viewer has opened the chat past its tutorial on this date (Date 02); false shows the tutorial',
  })
  chatTutorialSeen: boolean;

  @ApiPropertyOptional({
    type: ChangeStateDto,
    description:
      'Date 05: the change-time and change-place state -- cutoff, whether suggesting is allowed, the time slots, the originals after an agreed change, and the open suggestions. Absent from servers before Date 05.',
  })
  change?: ChangeStateDto;

  @ApiProperty({
    description:
      'Date 06 / 07: the end and cancel routes are on (DATE_ENDS_ENABLED). Off, the app renders no End date, Cancel or Report entry.',
  })
  endsEnabled: boolean;

  @ApiProperty({
    type: 'integer',
    description:
      'Date 07: the Show-up Rate points a cancel costs, from the rate config (a placeholder until the Show-up Rate screens)',
  })
  cancelPenaltyPoints: number;

  @ApiPropertyOptional({
    type: ChangePendingDto,
    nullable: true,
    description:
      "Date 05: the match's open suggestion with the earliest deadline (time first on a tie), for the hoisted request card; null when there is none",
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
      "Set for the match of a Date 06 end (Date 08's screen) and for both people of a timed-out date (Date 09's `date_timed_out`), picked from `end_reason` alone",
  })
  partnerScreen?: PartnerScreenName;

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
      "The NAME of the date's latest agreed place (no address), for the review's \"Did you meet at ...?\". Absent when the date has no venue. The date's own value, never typed by a person.",
  })
  placeName?: string;

  @ApiPropertyOptional({
    enum: REVIEW_VARIANTS,
    enumName: 'ReviewVariant',
    description:
      'Which review the viewer owes for this date (registry section 47), picked by the server from how it ended and who the viewer is in it. Absent when the date carries no review for the viewer (an end in the chat; the match of a cancel). A client reads an unknown value leniently and shows nothing review-like.',
  })
  reviewVariant?: ReviewVariant;

  @ApiPropertyOptional({
    description:
      "The viewer's own review of this date is sent (Review 01). Set with `reviewVariant`; the other person's review never matters.",
  })
  reviewSent?: boolean;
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

import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsEnum,
  IsIn,
  IsISO8601,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
} from 'class-validator';

import {
  ChangeEntry,
  ChangeKind,
  ChangeStatus,
} from '../entities/date-change-suggestion.entity';
import { PLACE_TYPES, type PlaceType } from '../util/change-rules';

/** How a suggestion reached the server: the Coordinate card's `I agree` or the one in the thread. */
export const CHANGE_SURFACES = ['coordinate_card', 'thread'] as const;
export type ChangeSurface = (typeof CHANGE_SURFACES)[number];

/** Body of `POST /dates/:id/suggestions` (Date 05, SHOWUP-196). */
export class SuggestChangeDto {
  @ApiProperty({
    enum: [ChangeKind.Time],
    description: 'Only the meet time can change (SHOWUP-221)',
  })
  @IsIn([ChangeKind.Time])
  kind: ChangeKind.Time;

  @ApiProperty({
    format: 'date-time',
    description:
      "The new meet time, one of the `change.slots` of the date payload (the match's free hours).",
  })
  @IsISO8601()
  time: string;

  @ApiProperty({
    enum: ChangeEntry,
    enumName: 'ChangeEntry',
    description:
      'Where the person started the suggestion (analytics `entry`, §42)',
  })
  @IsEnum(ChangeEntry)
  entry: ChangeEntry;

  @ApiPropertyOptional({
    format: 'uuid',
    description:
      '`Suggest another`: the suggestion this one answers. 409 when it is no longer open, so a counter never replaces a newer one the person has not seen.',
  })
  @IsOptional()
  @IsUUID()
  answersId?: string;

  @ApiProperty({
    format: 'uuid',
    description:
      'The id the phone gave this Suggest tap, the same on every resend: a resend is answered with the stored suggestion and fires nothing',
  })
  @IsUUID()
  clientId: string;

  @ApiPropertyOptional({
    description:
      "The person's IANA time zone, for the slot list (as `GET /me/date?tz=`). Absent: UTC, which only matters near local midnight.",
    example: 'Europe/Berlin',
  })
  @IsOptional()
  @IsString()
  @MaxLength(64)
  tz?: string;
}

/** Body of `POST /dates/:id/suggestions/:sid/agree`. */
export class AgreeChangeDto {
  @ApiProperty({ enum: CHANGE_SURFACES })
  @IsEnum(CHANGE_SURFACES)
  surface: ChangeSurface;
}

/** A stored place suggestion's snapshot. Only a `retired` one is ever read (SHOWUP-221). */
export class ChangePlaceDto {
  @ApiProperty()
  placeId: string;

  @ApiProperty()
  name: string;

  @ApiProperty({ enum: PLACE_TYPES })
  type: PlaceType;

  @ApiProperty()
  address: string;
}

/** The name of a place that was, or is, binding. */
export class ChangeWasPlaceDto {
  @ApiProperty()
  name: string;
}

/** A pending suggestion, as the Date screen's `change.pending` and `changeRequest` carry it. */
export class ChangePendingDto {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ enum: ChangeKind, enumName: 'ChangeKind' })
  kind: ChangeKind;

  @ApiProperty({ description: 'You sent it' })
  byYou: boolean;

  @ApiPropertyOptional({
    format: 'date-time',
    description: 'kind `time`: the suggested meet time',
  })
  time?: string;

  @ApiPropertyOptional({
    type: ChangePlaceDto,
    description: 'kind `place`: the suggested place',
  })
  place?: ChangePlaceDto;

  @ApiProperty({
    format: 'date-time',
    description: 'The meet time in force when this was suggested',
  })
  wasTime: string;

  @ApiProperty({
    type: ChangeWasPlaceDto,
    nullable: true,
    description: 'The meet place in force when this was suggested',
  })
  wasPlace: ChangeWasPlaceDto | null;

  @ApiProperty({
    format: 'date-time',
    description: 'Meet time - 0:45; unanswered by then, it expires',
  })
  deadline: string;

  @ApiProperty({ format: 'date-time' })
  createdAt: string;
}

/** A suggestion with its history, for the chat thread's cards and system lines. */
export class ChangeSuggestionDto extends ChangePendingDto {
  @ApiProperty({ enum: ChangeStatus, enumName: 'ChangeStatus' })
  status: ChangeStatus;

  @ApiPropertyOptional({
    format: 'date-time',
    description:
      'When messaging opened, on a suggestion made before that and still open then: its card is the first in the thread',
  })
  messagingOpenedAt?: string;

  @ApiPropertyOptional({
    format: 'date-time',
    description: 'When it was agreed, kept or retired',
  })
  answeredAt?: string;

  @ApiPropertyOptional({ format: 'date-time', description: 'When it expired' })
  expiredAt?: string;

  @ApiPropertyOptional({
    format: 'date-time',
    description: 'Expired: the meet time that stayed binding',
  })
  expiredBindingTime?: string;
}

/** `change` on the `GET /me/date` payload (Date 05). */
export class ChangeStateDto {
  @ApiProperty({
    format: 'date-time',
    description: 'Meet time - 0:45: from here nobody can suggest or agree',
  })
  cutoffAt: string;

  @ApiProperty({
    type: [String],
    format: 'date-time',
    description:
      "Meet times you can suggest: 15-minute starts inside the match's free hours, after the meet time, before local midnight, with 30 minutes of them left. `changeAllowed` says whether one can be suggested now.",
  })
  slots: string[];

  @ApiPropertyOptional({
    format: 'date-time',
    description: 'The meet time before the first agreed time change',
  })
  timeWas?: string;

  @ApiProperty({ type: [ChangePendingDto] })
  pending: ChangePendingDto[];
}

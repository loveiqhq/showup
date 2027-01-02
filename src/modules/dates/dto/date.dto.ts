import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import {
  IsEnum,
  IsIn,
  ValidateIf,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
  ValidateBy,
  type ValidationArguments,
} from 'class-validator';

import { DateChatMessage } from '../entities/date-chat-message.entity';
import { DateEntity } from '../entities/date.entity';
import {
  CANCEL_MESSAGE_MAX,
  CANCEL_MESSAGE_MIN,
  CLIENT_CANCEL_ENTRIES,
  CancelEntry,
} from '../util/date-cancel';
import { DateStatus } from '../util/date-lifecycle';
import { CHAT_MESSAGE_MAX_LENGTH, ChatReason } from '../util/pre-date-chat';

/** Body for confirming a date happened, with a rating. */
export class ConfirmHappenedDto {
  @ApiProperty({
    type: 'integer',
    minimum: 1,
    maximum: 5,
    description: 'Your rating of the date, from 1 to 5',
    example: 5,
  })
  @IsInt()
  @Min(1)
  @Max(5)
  rating: number;
}

/**
 * Length in UTF-16 code units (JS `.length`, Kotlin `String.length`, Swift `utf16.count`): the unit
 * the apps count in. class-validator's own MinLength/MaxLength count code points, so an emoji would
 * be 1 here and 2 on the phone, and the counter and the server would disagree.
 * A NUL is refused here too: Postgres `text` cannot store U+0000, so it would fail the cancel's
 * transaction with a 500 instead of a 400.
 */
function Utf16Length(min: number, max: number): PropertyDecorator {
  return ValidateBy({
    name: 'utf16Length',
    validator: {
      validate: (v: unknown) =>
        typeof v === 'string' &&
        v.length >= min &&
        v.length <= max &&
        !v.includes('\u0000'),
      defaultMessage: ({ property }: ValidationArguments) =>
        `${property} must be between ${min} and ${max} characters, with no NUL`,
    },
  });
}

/** Body of `POST /dates/:id/cancel` (Date 07, SHOWUP-214). */
export class CancelDateDto {
  @ApiProperty({
    description: `Why, for the other person to read. Trimmed by the server, then ${CANCEL_MESSAGE_MIN} to ${CANCEL_MESSAGE_MAX} characters (UTF-16 code units). With entry \`calloff_card\` it is not checked or used: the server sends the requester's own "I can't make it today" message.`,
    minLength: CANCEL_MESSAGE_MIN,
    maxLength: CANCEL_MESSAGE_MAX,
  })
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @ValidateIf((o: CancelDateDto) => o.entry !== CancelEntry.CalloffCard)
  @IsString()
  @Utf16Length(CANCEL_MESSAGE_MIN, CANCEL_MESSAGE_MAX)
  message: string;

  @ApiPropertyOptional({
    enum: CLIENT_CANCEL_ENTRIES,
    enumName: 'CancelEntry',
    default: CancelEntry.CancelLink,
    description:
      "Where the cancel started (registry §55). A client may send `cancel_link` or `calloff_card` (the declined call-off card, Date 11); `calloff_expired` is the server's alone.",
  })
  @IsOptional()
  @IsIn(CLIENT_CANCEL_ENTRIES)
  entry?: CancelEntry;
}

/** A date as seen by one of its participants. */
export class DateDto {
  @ApiProperty()
  id: string;

  @ApiProperty({ description: 'The other person on this date' })
  otherUserId: string;

  @ApiProperty()
  scheduledAt: Date;

  @ApiProperty({
    type: String,
    nullable: true,
    description: 'The suggested venue, if one was chosen',
  })
  venueId: string | null;

  @ApiProperty({ enum: DateStatus })
  status: DateStatus;

  @ApiProperty({ description: 'Whether you have confirmed the date happened' })
  youConfirmedHappened: boolean;

  @ApiProperty({
    description: 'Whether the other person has confirmed the date happened',
  })
  otherConfirmedHappened: boolean;

  static from(d: DateEntity, viewerId: string): DateDto {
    const viewerIsA = d.userAId === viewerId;
    return {
      id: d.id,
      otherUserId: viewerIsA ? d.userBId : d.userAId,
      scheduledAt: d.scheduledAt,
      venueId: d.venueId,
      status: d.status,
      youConfirmedHappened: viewerIsA
        ? d.aConfirmedHappened
        : d.bConfirmedHappened,
      otherConfirmedHappened: viewerIsA
        ? d.bConfirmedHappened
        : d.aConfirmedHappened,
    };
  }
}

/**
 * Body for a chat message (Date 02): the text, and the chip's reason when one was selected. A message
 * typed with no chip carries none; `change_time` (it opens a picker) and `change_place` (retired) are refused.
 */
export class SendChatMessageDto {
  @ApiPropertyOptional({
    enum: ChatReason,
    enumName: 'ChatReason',
    description:
      "The selected chip's reason (§40); absent for a message typed with no chip",
    example: ChatReason.RunningLate,
  })
  @IsOptional()
  @IsEnum(ChatReason)
  reason?: ChatReason;

  @ApiProperty({
    description: `The message, trimmed: 1 to ${CHAT_MESSAGE_MAX_LENGTH} characters. Private to the two people.`,
    minLength: 1,
    maxLength: CHAT_MESSAGE_MAX_LENGTH,
  })
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @IsNotEmpty()
  @MaxLength(CHAT_MESSAGE_MAX_LENGTH)
  body: string;

  @ApiPropertyOptional({
    format: 'uuid',
    description:
      'The id the phone gave this message, the same on every resend: a message with an id already sent ' +
      'on this date by you is answered with that copy, never added twice (Date 02 J)',
  })
  @IsOptional()
  @IsUUID()
  clientId?: string;
}

/** A single pre-date chat message as seen by a participant. */
export class ChatMessageDto {
  @ApiProperty()
  id: string;

  /** Null for a message typed with no chip selected (Date 02). */
  @ApiProperty({ enum: ChatReason, enumName: 'ChatReason', nullable: true })
  reason: ChatReason | null;

  @ApiProperty({
    type: String,
    nullable: true,
    description:
      'The text. Null only on a SHOWUP-115 message sent with a reason alone',
  })
  body: string | null;

  @ApiProperty({ description: 'Whether you are the sender of this message' })
  fromYou: boolean;

  @ApiProperty()
  createdAt: Date;

  @ApiProperty({
    type: Boolean,
    nullable: true,
    description:
      'Your message: whether the other person has read the chat since. Theirs: null',
  })
  read: boolean | null;

  @ApiPropertyOptional({
    type: String,
    format: 'uuid',
    nullable: true,
    description:
      'Your message: the id your phone gave it, to match a resend against the thread (Date 02 J). Theirs: null',
  })
  clientId: string | null;

  /** `otherReadAt`: when the OTHER person last read the chat, for the receipt on the viewer's own messages. */
  static from(
    m: DateChatMessage,
    viewerId: string,
    otherReadAt: Date | null,
  ): ChatMessageDto {
    const fromYou = m.senderId === viewerId;
    return {
      id: m.id,
      reason: m.reason,
      body: m.body,
      fromYou,
      createdAt: m.createdAt,
      read: fromYou
        ? otherReadAt !== null && otherReadAt.getTime() >= m.createdAt.getTime()
        : null,
      clientId: fromYou ? m.clientId : null,
    };
  }
}

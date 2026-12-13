import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsEnum,
  IsISO8601,
  IsLatitude,
  IsLongitude,
  IsNumber,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

import {
  IM_HERE_STATES,
  IM_HERE_WINDOW_STATES,
  ImHereBlock,
  ImHereEntry,
  type ImHereState,
  type ImHereWindowState,
} from '../util/im-here';

/**
 * Body of `POST /dates/:id/im-here` (Date 03, SHOWUP-211; spec R6, R7): one location fix, sent for
 * the server to check. The point and its accuracy are stored for the record only: never sent back,
 * logged or put in an event, and no distance is ever answered.
 */
export class CreateImHereDto {
  @ApiProperty({ minimum: -90, maximum: 90, example: 52.5186 })
  @IsLatitude()
  latitude: number;

  @ApiProperty({ minimum: -180, maximum: 180, example: 13.3761 })
  @IsLongitude()
  longitude: number;

  @ApiPropertyOptional({
    description:
      'Horizontal accuracy of the fix in metres (checked: worse than 100 m is refused as inaccurate; stored)',
    minimum: 0,
    maximum: 100000,
  })
  @IsOptional()
  @IsNumber({ allowNaN: false, allowInfinity: false })
  @Min(0)
  @Max(100000)
  accuracyM?: number;

  @ApiProperty({
    enum: ImHereEntry,
    enumName: 'ImHereEntry',
    description: "Where the I'm here tap started (registry §41)",
  })
  @IsEnum(ImHereEntry)
  entry: ImHereEntry;

  @ApiProperty({
    format: 'date-time',
    description:
      "The phone's clock at the tap. It is the tap's time when within 60 s of the server's clock; otherwise the server's time is used. That time must be inside the window.",
  })
  @IsISO8601({ strict: true })
  clientTime: string;

  @ApiProperty({
    format: 'uuid',
    description:
      'The id the phone gave this tap; a resend of the same tap is answered with the stored state',
  })
  @IsUUID('4')
  clientId: string;
}

/** Body of `POST /dates/:id/im-here/scan`: the text read from the other person's QR code. */
export class ImHereScanDto {
  @ApiProperty({
    description:
      "The scanned code exactly as read. Anything that is not the other person's valid code for this date is refused with `bad_code`.",
    maxLength: 4096,
  })
  @IsString()
  @MaxLength(4096)
  code: string;
}

/** `GET /dates/:id/im-here/code`: the viewer's own code, for the other person to scan. */
export class ImHereCodeDto {
  @ApiProperty({
    description:
      'A compact signed token (71 characters) to render as a QR code. Valid only for the other person of this date, until expiresAt. Never holds a location. Issued from meet − 10 on.',
    example: 'AX-cK6Tojx...',
  })
  code: string;

  @ApiProperty({
    format: 'date-time',
    description:
      "The date's end (meet + 2 h): the code is refused from then on",
  })
  expiresAt: string;
}

/**
 * The viewer's I'm here (spec R5): the Date screen's `imHere` block and the answer of every I'm here
 * call. Never a method, a coordinate, an accuracy, a distance, a code or the other person's id.
 */
export class ImHereDto implements ImHereBlock {
  @ApiProperty({
    enum: IM_HERE_STATES,
    enumName: 'ImHereState',
    description:
      "`none` until the viewer's own I'm here is stored (a tap, a scan, or being confirmed); `you` while only the viewer's is; `both` once the other person's is too",
  })
  state: ImHereState;

  @ApiProperty({
    description:
      'They met for a fact: a code scan, or one confirmed the other ("{name} is here"). Both I\'m here by GPS alone leave it false.',
  })
  met: boolean;

  @ApiProperty({
    enum: IM_HERE_WINDOW_STATES,
    enumName: 'ImHereWindow',
    description:
      "The server's clock against the window (meet − 10 … meet + 30 of the latest agreed time, both edges inclusive)",
  })
  window: ImHereWindowState;

  @ApiProperty({
    format: 'date-time',
    description: 'meetAt − 10 minutes: the bar reads "From {time}" before it',
  })
  opensAt: string;

  @ApiProperty({
    format: 'date-time',
    description: 'meetAt + 30 minutes: after it, the bar offers only the scan',
  })
  closesAt: string;

  @ApiProperty({
    description: "The other person's I'm here is stored",
  })
  partnerHere: boolean;

  @ApiProperty({
    type: String,
    format: 'date-time',
    nullable: true,
    description:
      'When the other person\'s I\'m here was stored (the time on their "{name} is here" card); null while partnerHere is false',
  })
  partnerHereAt: string | null;

  @ApiProperty({
    type: String,
    nullable: true,
    description:
      "Once both are here: the viewer's Match Mate question id (GET /ice-breakers), different from the other person's. Null before, or when fewer than two questions are active.",
    example: 'ib_007',
  })
  iceBreakerId: string | null;
}

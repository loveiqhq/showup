import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsIn,
  ValidateIf,
  IsString,
  MaxLength,
} from 'class-validator';

import {
  ATTENDANCE,
  CHARM_IDS,
  MAX_PLACE_TEXT,
  REVIEW_VIBES,
} from '../util/review-rules';

/**
 * Body of `POST /dates/:id/review` (Review 01, SHOWUP-203): the SHOWN answers of the `normal` review
 * and nothing else. Which are required, and which are refused as unasked, depends on the answers (the
 * reference's `complete()`), so the DTO only types them (an optional key may be absent but never JSON null: `@IsOptional()` would let null through every validator) and the service applies those rules. A key not
 * listed here is a 400 under the app's `forbidNonWhitelisted` pipe.
 */
export class SubmitReviewDto {
  @ApiProperty({
    enum: ATTENDANCE,
    enumName: 'ReviewAttendance',
    description: 'Did you show up to the match? (registry section 48)',
  })
  @IsIn(ATTENDANCE)
  selfAttendance: string;

  @ApiProperty({
    enum: ATTENDANCE,
    enumName: 'ReviewAttendance',
    description: 'Did the match show up? (registry section 48)',
  })
  @IsIn(ATTENDANCE)
  partnerAttendance: string;

  @ApiPropertyOptional({
    description:
      'Did you meet at the agreed place? Asked only when both people showed up.',
  })
  @ValidateIf((_, v) => v !== undefined)
  @IsBoolean()
  metAtPlace?: boolean;

  @ApiPropertyOptional({
    description:
      'Did you meet at the agreed time? Asked only when both people showed up.',
  })
  @ValidateIf((_, v) => v !== undefined)
  @IsBoolean()
  metAtTime?: boolean;

  @ApiPropertyOptional({
    maxLength: MAX_PLACE_TEXT,
    description:
      'Where did you meet? Required, non-blank, when metAtPlace is false; refused otherwise. Kept apart, never read back.',
  })
  @ValidateIf((_, v) => v !== undefined)
  @IsString()
  @MaxLength(MAX_PLACE_TEXT)
  metPlaceText?: string;

  @ApiPropertyOptional({
    example: '19:30',
    description:
      'When did you meet, HH:mm? Required when metAtTime is false; refused otherwise. Kept apart, never read back.',
  })
  @ValidateIf((_, v) => v !== undefined)
  @IsString()
  @MaxLength(5)
  metTime?: string;

  @ApiPropertyOptional({
    enum: REVIEW_VIBES,
    enumName: 'ReviewVibe',
    description:
      'How was your time? (registry section 50) Required when both showed up.',
  })
  @ValidateIf((_, v) => v !== undefined)
  @IsIn(REVIEW_VIBES)
  vibe?: string;

  @ApiPropertyOptional({
    type: [String],
    enum: CHARM_IDS,
    enumName: 'CharmId',
    description:
      'The charms sent (registry section 51), any number. Allowed only after see_again or no_spark; deduplicated.',
  })
  @ValidateIf((_, v) => v !== undefined)
  @IsArray()
  @ArrayMaxSize(CHARM_IDS.length * 2)
  @IsIn(CHARM_IDS, { each: true })
  charmIds?: string[];
}

/** The reply to `POST /dates/:id/review`: the person's review is stored (now, or by an earlier send). */
export class SubmitReviewResponseDto {
  @ApiProperty({ example: true })
  reviewSent: boolean;
}

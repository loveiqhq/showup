import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';

import {
  CLIENT_END_ENTRIES,
  CLIENT_END_REASONS,
  EndEntry,
  EndReason,
} from '../util/date-end';

/** Body of `POST /dates/:id/end` (Date 06, SHOWUP-197). */
export class EndDateDto {
  @ApiProperty({
    enum: CLIENT_END_REASONS,
    enumName: 'DateEndReason',
    description:
      "How the person ended the date (registry §43). Every end needs the caller's own I'm here. `met` needs the agreed meet time to have come. `partner_no_show` needs meet + 10 minutes and the two not to have met for a fact. `uncomfortable` has no time rule. `met` and `uncomfortable` also confirm the other person.",
  })
  @IsIn(CLIENT_END_REASONS)
  reason: EndReason;

  @ApiProperty({
    enum: CLIENT_END_ENTRIES,
    enumName: 'EndEntry',
    description: 'Where the end started (registry §45)',
  })
  @IsIn(CLIENT_END_ENTRIES)
  entry: EndEntry;
}

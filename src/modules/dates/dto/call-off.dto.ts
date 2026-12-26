import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn } from 'class-validator';

import {
  DateCallOffDto,
  EndedOutcomeDto,
} from '../../date-screen/dto/active-date.dto';
import {
  CALL_OFF_ANSWER_ENTRIES,
  CALL_OFF_ANSWERS,
  type CallOffAnswer,
  type CallOffAnswerEntry,
  MATCH_AGAIN_ANSWERS,
  type MatchAgainAnswer,
} from '../util/call-off';

/** Body of `POST /dates/:id/call-off/answer` (Date 11). */
export class CallOffAnswerDto {
  @ApiProperty({ enum: CALL_OFF_ANSWERS, enumName: 'CallOffAnswer' })
  @IsIn(CALL_OFF_ANSWERS)
  answer: CallOffAnswer;

  @ApiProperty({
    enum: CALL_OFF_ANSWER_ENTRIES,
    enumName: 'CallOffAnswerEntry',
    description:
      'Where it was answered (registry §57): the chat card or the Date screen',
  })
  @IsIn(CALL_OFF_ANSWER_ENTRIES)
  entry: CallOffAnswerEntry;
}

/** Body of `POST /dates/:id/match-again` (Date 11). */
export class MatchAgainDto {
  @ApiProperty({ enum: MATCH_AGAIN_ANSWERS, enumName: 'MatchAgainAnswer' })
  @IsIn(MATCH_AGAIN_ANSWERS)
  answer: MatchAgainAnswer;
}

/**
 * The reply to an answer. Exactly one key is set: `callOff` after Keep (the request, now `kept`),
 * `ended` after Agree (the viewer's `called_off` outcome, as `GET /me/date` would return it).
 */
export class CallOffAnswerResultDto {
  @ApiPropertyOptional({ type: DateCallOffDto })
  callOff?: DateCallOffDto;

  @ApiPropertyOptional({ type: EndedOutcomeDto })
  ended?: EndedOutcomeDto;
}

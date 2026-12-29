import {
  Body,
  Controller,
  HttpCode,
  NotFoundException,
  Post,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  ApiBearerAuth,
  ApiNoContentResponse,
  ApiOperation,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import {
  IsEnum,
  IsIn,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { CALL_OFF_ANSWERS, type CallOffAnswer } from '../dates/util/call-off';
import { CLIENT_END_REASONS, EndReason } from '../dates/util/date-end';
import {
  CHAT_MESSAGE_MAX_LENGTH,
  ChatReason,
} from '../dates/util/pre-date-chat';
import { User } from '../users/entities/user.entity';
import { DateDevService } from './date-dev.service';

/** The test match's answer to a call-off request (Date 11). */
export class DevCallOffAnswerDto {
  @ApiProperty({ enum: CALL_OFF_ANSWERS, enumName: 'CallOffAnswer' })
  @IsIn(CALL_OFF_ANSWERS)
  answer: CallOffAnswer;
}

export class CreateDevDateDto {
  @ApiProperty({
    type: 'integer',
    minimum: 1,
    maximum: 2880,
    description:
      'Meet time, minutes from now. Over 90 is state A, 90 or under is B',
  })
  @IsInt()
  @Min(1)
  @Max(2880)
  minutesFromNow: number;
}

/** The test match's message, as the real send takes it (Date 02): text, and a reason or none. */
export class DevDateMessageDto {
  @ApiPropertyOptional({ enum: ChatReason, enumName: 'ChatReason' })
  @IsOptional()
  @IsEnum(ChatReason)
  reason?: ChatReason;

  @ApiProperty({ minLength: 1, maxLength: CHAT_MESSAGE_MAX_LENGTH })
  @IsString()
  @IsNotEmpty()
  @MaxLength(CHAT_MESSAGE_MAX_LENGTH)
  body: string;
}

/** The test match's change suggestion (Date 05). */
export class DevDateChangeDto {
  @ApiPropertyOptional({
    type: 'integer',
    minimum: 1,
    maximum: 720,
    default: 30,
    description:
      'Minutes after the meet time, moved to a listed slot when there is one',
  })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(720)
  minutesLater?: number;
}

/** How the test match ends the caller's date (Date 06). */
export class DevDatePartnerEndsDto {
  @ApiProperty({ enum: CLIENT_END_REASONS, enumName: 'DateEndReason' })
  @IsIn(CLIENT_END_REASONS)
  reason: EndReason;
}

/**
 * Walking the Date screen on an emulator (Date 01, SHOWUP-193). Debug builds only -- the apps'
 * dev menu calls these -- and refused in production, as `PUT /dev/plan-tier` is.
 */
@ApiTags('dev')
@ApiBearerAuth()
@Controller('dev/date')
export class DateDevController {
  constructor(
    private readonly dev: DateDevService,
    private readonly config: ConfigService,
  ) {}

  @Post()
  @HttpCode(204)
  @ApiOperation({ operationId: 'createDevDate' })
  @ApiNoContentResponse()
  async create(
    @CurrentUser() user: User,
    @Body() dto: CreateDevDateDto,
  ): Promise<void> {
    this.refuseInProduction();
    await this.dev.createDate(user.id, dto.minutesFromNow);
  }

  @Post('message')
  @HttpCode(204)
  @ApiOperation({ operationId: 'sendDevDateMessage' })
  @ApiNoContentResponse()
  async message(
    @CurrentUser() user: User,
    @Body() dto: DevDateMessageDto,
  ): Promise<void> {
    this.refuseInProduction();
    await this.dev.message(user.id, dto.reason ?? null, dto.body);
  }

  @Post('end')
  @HttpCode(204)
  @ApiOperation({ operationId: 'endDevDate' })
  @ApiNoContentResponse()
  async end(@CurrentUser() user: User): Promise<void> {
    this.refuseInProduction();
    await this.dev.endDate(user.id);
  }

  /**
   * The test match tells the caller "I can't make it today" and asks to call the date off together
   * (Date 11), through the real paths: the chat window and the request rules apply, so it is refused
   * (409) outside meet - 1:30 ... meet. The caller sees the request (D / E).
   */
  @Post('partner-calls-off')
  @HttpCode(204)
  @ApiOperation({ operationId: 'callOffDevDateAsPartner' })
  @ApiNoContentResponse()
  async partnerCallsOff(@CurrentUser() user: User): Promise<void> {
    this.refuseInProduction();
    await this.dev.partnerCallsOff(user.id);
  }

  /** The test match answers the caller's call-off request (Date 11), through the real path. */
  @Post('partner-answers-call-off')
  @HttpCode(204)
  @ApiOperation({ operationId: 'answerDevDateCallOffAsPartner' })
  @ApiNoContentResponse()
  async partnerAnswersCallOff(
    @CurrentUser() user: User,
    @Body() dto: DevCallOffAnswerDto,
  ): Promise<void> {
    this.refuseInProduction();
    await this.dev.partnerAnswersCallOff(user.id, dto.answer);
  }

  /**
   * Expires the caller's open call-off request now (Date 11): the expiry sweep's own cancel, whatever
   * the meet time, so the caller lands on L and the test match on "had to cancel".
   */
  @Post('call-off/expire')
  @HttpCode(204)
  @ApiOperation({ operationId: 'expireDevDateCallOff' })
  @ApiNoContentResponse()
  async expireCallOff(@CurrentUser() user: User): Promise<void> {
    this.refuseInProduction();
    await this.dev.expireCallOff(user.id);
  }

  /** The test match cancels the caller's date from the red link (Date 07), through the real path: the caller lands on H. */
  @Post('partner-cancels')
  @HttpCode(204)
  @ApiOperation({ operationId: 'cancelDevDateAsPartner' })
  @ApiNoContentResponse()
  async partnerCancels(@CurrentUser() user: User): Promise<void> {
    this.refuseInProduction();
    await this.dev.partnerCancels(user.id);
  }

  /**
   * The test match ends the caller's date from Date 06 (we met, no-show or uncomfortable), through
   * the real path: the caller sees the match's side of it.
   */
  @Post('partner-ends')
  @HttpCode(204)
  @ApiOperation({ operationId: 'endDevDateAsPartner' })
  @ApiNoContentResponse()
  async partnerEnds(
    @CurrentUser() user: User,
    @Body() dto: DevDatePartnerEndsDto,
  ): Promise<void> {
    this.refuseInProduction();
    await this.dev.partnerEnds(user.id, dto.reason);
  }

  /** The +2 h switch closes the caller's test date now (Date 09), regardless of the switch and the due time. */
  @Post('time-out')
  @HttpCode(204)
  @ApiOperation({ operationId: 'timeOutDevDate' })
  @ApiNoContentResponse()
  async timeOut(@CurrentUser() user: User): Promise<void> {
    this.refuseInProduction();
    await this.dev.timeOut(user.id);
  }

  /** The test match's account is blocked or deleted now (Date 12): the caller's test date closes through the real path. */
  @Post('account-gone')
  @HttpCode(204)
  @ApiOperation({ operationId: 'accountGoneDevDate' })
  @ApiNoContentResponse()
  async accountGone(@CurrentUser() user: User): Promise<void> {
    this.refuseInProduction();
    await this.dev.accountGone(user.id);
  }

  /**
   * The test match taps I'm here (Date 03, SHOWUP-211) at the meeting point, through the real service,
   * so the window, the 50 m check, the event and the push to the caller are exactly production's. 409
   * `outside_window` before meet − 10 or after + 30; 204 and nothing new once she is here.
   */
  @Post('im-here')
  @HttpCode(204)
  @ApiOperation({ operationId: 'devPartnerImHere' })
  @ApiNoContentResponse()
  async imHere(@CurrentUser() user: User): Promise<void> {
    this.refuseInProduction();
    await this.dev.partnerImHere(user.id);
  }

  /**
   * The test match suggests a new time for the caller's test date (Date 05), through the real
   * path, so the push, the event and the replacement of an open one behave as in production.
   */
  @Post('change')
  @HttpCode(204)
  @ApiOperation({ operationId: 'createDevDateChange' })
  @ApiNoContentResponse()
  async change(
    @CurrentUser() user: User,
    @Body() dto: DevDateChangeDto,
  ): Promise<void> {
    this.refuseInProduction();
    await this.dev.suggestChange(user.id, dto.minutesLater ?? 30);
  }

  /** The test match agrees to the caller's open suggestion (Date 05). 404 when there is none. */
  @Post('change/agree')
  @HttpCode(204)
  @ApiOperation({ operationId: 'agreeDevDateChange' })
  @ApiNoContentResponse()
  async agreeChange(@CurrentUser() user: User): Promise<void> {
    this.refuseInProduction();
    await this.dev.agreeChange(user.id);
  }

  /** The test match keeps the original (SHOWUP-221). 404 when the caller has no open suggestion. */
  @Post('change/keep')
  @HttpCode(204)
  @ApiOperation({ operationId: 'keepDevDateOriginal' })
  @ApiNoContentResponse()
  async keepOriginal(@CurrentUser() user: User): Promise<void> {
    this.refuseInProduction();
    await this.dev.keepOriginal(user.id);
  }

  /** Makes the test date's open suggestions due now and runs the expiry once (Date 05). */
  @Post('change/expire')
  @HttpCode(204)
  @ApiOperation({ operationId: 'expireDevDateChange' })
  @ApiNoContentResponse()
  async expireChange(@CurrentUser() user: User): Promise<void> {
    this.refuseInProduction();
    await this.dev.expireChanges(user.id);
  }

  private refuseInProduction(): void {
    if (this.config.get<string>('app.env') === 'production') {
      throw new NotFoundException();
    }
  }
}

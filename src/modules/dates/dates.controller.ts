import {
  Body,
  Controller,
  Get,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
} from '@nestjs/common';
import {
  DateCallOffDto,
  EndedOutcomeDto,
} from '../date-screen/dto/active-date.dto';
import {
  ApiBearerAuth,
  ApiBody,
  ApiConflictResponse,
  ApiCreatedResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
} from '@nestjs/swagger';

import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { User } from '../users/entities/user.entity';
import { PlacesService } from '../places/places.service';
import { ChangePlacesDto, ChangePlacesQueryDto } from './dto/change-places.dto';
import {
  AgreeChangeDto,
  ChangeSuggestionDto,
  SuggestChangeDto,
} from './dto/change.dto';
import { ChangeSuggestionsService } from './change-suggestions.service';
import {
  CreateImHereDto,
  ImHereCodeDto,
  ImHereDto,
  ImHereScanDto,
} from './dto/im-here.dto';
import { ImHereService } from './im-here.service';
import {
  CancelDateDto,
  ChatMessageDto,
  ConfirmHappenedDto,
  DateDto,
  SendChatMessageDto,
} from './dto/date.dto';
import { DateCancelService } from './date-cancel.service';
import { CallOffService } from './call-off.service';
import {
  CallOffAnswerDto,
  CallOffAnswerResultDto,
  MatchAgainDto,
} from './dto/call-off.dto';
import { DateEndService } from './date-end.service';
import { EndDateDto } from './dto/end-date.dto';
import { DatesService } from './dates.service';

@ApiTags('dates')
@ApiBearerAuth()
@Controller()
export class DatesController {
  constructor(
    private readonly dates: DatesService,
    private readonly imHere: ImHereService,
    private readonly places: PlacesService,
    private readonly changes: ChangeSuggestionsService,
    private readonly ends: DateEndService,
    private readonly cancels: DateCancelService,
    private readonly callOffs: CallOffService,
  ) {}

  /** The dates the user is part of. */
  @Get('me/dates')
  @ApiOperation({ operationId: 'listDates' })
  @ApiOkResponse({ type: [DateDto] })
  async list(@CurrentUser() user: User): Promise<DateDto[]> {
    const dates = await this.dates.listForUser(user.id);
    return dates.map((d) => DateDto.from(d, user.id));
  }

  /**
   * Cancel my date (Date 07, SHOWUP-214): one date not confirmed for the canceller, a permanent pair
   * block, the match told and shown the message (20 to 300 characters, trimmed).
   */
  @Post('dates/:id/cancel')
  @ApiOperation({ operationId: 'cancelDate' })
  @ApiBody({ type: CancelDateDto })
  @HttpCode(200)
  @ApiOkResponse({ type: EndedOutcomeDto })
  async cancel(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CancelDateDto,
  ): Promise<EndedOutcomeDto> {
    return this.cancels.cancel(id, user.id, dto);
  }

  /**
   * Ask the other person to call the date off together (Date 11, SHOWUP-215). No body. Only the person
   * who sent "I can't make it today" on this date, while it is `confirmed` and before the agreed meet
   * time, once per date ever. 200 with the stored request (`open`). 409 with a body `code` of
   * `call_off_not_sender`, `call_off_exists`, `call_off_closed` (from the meet time on) or
   * `date_not_active`; nothing is stored or emitted on a refusal.
   */
  @Post('dates/:id/call-off')
  @ApiOperation({ operationId: 'requestDateCallOff' })
  @HttpCode(200)
  @ApiOkResponse({ type: DateCallOffDto })
  @ApiConflictResponse({
    description:
      'Body `code`: `call_off_not_sender` | `call_off_exists` | `call_off_closed` | `date_not_active`',
  })
  async requestCallOff(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<DateCallOffDto> {
    return this.callOffs.request(id, user.id);
  }

  /**
   * Answer the other person's call-off request (Date 11): `keep` or `agree`, and where it was answered
   * (`chat` or `date_screen`). Only the other person, only while the request is open and before the
   * deadline. 200 with `callOff` (`kept`) after Keep, or `ended` (the viewer's `called_off` outcome)
   * after Agree, which in one transaction marks the date `called_off`, stores both I'm heres, closes the
   * chat and any open suggestion. 409 with a body `code` of `call_off_not_found`, `call_off_answered`,
   * `call_off_expired`, `call_off_requester` or `date_not_active` (also the loser of a race with a
   * cancel or the expiry).
   */
  @Post('dates/:id/call-off/answer')
  @ApiOperation({ operationId: 'answerDateCallOff' })
  @ApiBody({ type: CallOffAnswerDto })
  @HttpCode(200)
  @ApiOkResponse({ type: CallOffAnswerResultDto })
  @ApiConflictResponse({
    description:
      'Body `code`: `call_off_not_found` | `call_off_answered` | `call_off_expired` | `call_off_requester` | `date_not_active`',
  })
  async answerCallOff(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CallOffAnswerDto,
  ): Promise<CallOffAnswerResultDto> {
    return this.callOffs.answer(id, user.id, dto);
  }

  /**
   * Match again (Date 11, J/K): the caller's private `yes` or `no`, stored on every tap (a toggle until
   * the person marks the outcome seen with `ended/seen`, then locked). 204; the other person's answer
   * is never readable. 409 with a body `code` of `match_again_closed` (after `ended/seen`) or
   * `date_not_called_off`; 403 when the caller is not on the date.
   */
  @Post('dates/:id/match-again')
  @ApiOperation({ operationId: 'answerMatchAgain' })
  @ApiBody({ type: MatchAgainDto })
  @HttpCode(204)
  @ApiNoContentResponse()
  @ApiConflictResponse({
    description: 'Body `code`: `match_again_closed` | `date_not_called_off`',
  })
  async matchAgain(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: MatchAgainDto,
  ): Promise<void> {
    await this.callOffs.matchAgain(id, user.id, dto);
  }

  /** Confirm the date happened and rate it. Completes once both people confirm. */
  @Post('dates/:id/confirm')
  @ApiOperation({ operationId: 'confirmDate' })
  @HttpCode(200)
  @ApiOkResponse({ type: DateDto })
  async confirm(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ConfirmHappenedDto,
  ): Promise<DateDto> {
    const date = await this.dates.confirmHappened(id, user.id, dto.rating);
    return DateDto.from(date, user.id);
  }

  /** Report that the other person did not show up. A date outcome — separate from reporting a problem. */
  @Post('dates/:id/no-show')
  @ApiOperation({ operationId: 'reportDateNoShow' })
  @HttpCode(200)
  @ApiOkResponse({ type: DateDto })
  async noShow(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<DateDto> {
    const date = await this.dates.reportNoShow(id, user.id);
    return DateDto.from(date, user.id);
  }

  /** The chat messages on a date, oldest first, with read receipts on your own (SHOWUP-115, Date 02). */
  @Get('dates/:id/chat')
  @ApiOperation({ operationId: 'listDateChatMessages' })
  @ApiOkResponse({ type: [ChatMessageDto] })
  async listChat(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<ChatMessageDto[]> {
    const { messages, otherReadAt } = await this.dates.listChatMessages(
      id,
      user.id,
    );
    return messages.map((m) => ChatMessageDto.from(m, user.id, otherReadAt));
  }

  /**
   * The caller has read the date's chat (Date 01, SHOWUP-193). Messages from the other person
   * after this are unread -- what moves the Date screen's Coordinate card into state C. Date 02's
   * chat calls it when the thread opens. Idempotent.
   */
  @Post('dates/:id/chat/read')
  @ApiOperation({ operationId: 'markDateChatRead' })
  @HttpCode(204)
  @ApiNoContentResponse()
  async markChatRead(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<void> {
    await this.dates.markChatRead(id, user.id);
  }

  /** The caller tapped "Open the chat" on this date's tutorial (Date 02, frame A). Idempotent. */
  @Post('dates/:id/chat/tutorial')
  @ApiOperation({ operationId: 'markChatTutorialSeen' })
  @HttpCode(204)
  @ApiNoContentResponse()
  async markChatTutorialSeen(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<void> {
    await this.dates.markChatTutorialSeen(id, user.id);
  }

  /**
   * Ends the date for both people from the Date screen (Date 06, SHOWUP-197): we met, my date is not
   * showing up, or I do not feel comfortable. 200 with the outcome; 409 with a body `code` of
   * `date_not_active` (over already, or the other person got there first), `not_checked_in` (no
   * I'm here of the caller's own, Date 03), `before_meet` (met before the agreed time),
   * `before_no_show_time` (a no-show before meet + 10 min) or `met_for_a_fact` (a no-show once the two
   * met for a fact); 404 while `DATE_ENDS_ENABLED` is off.
   */
  @Post('dates/:id/end')
  @ApiOperation({ operationId: 'endDate' })
  @HttpCode(200)
  @ApiOkResponse({ type: EndedOutcomeDto })
  async end(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: EndDateDto,
  ): Promise<EndedOutcomeDto> {
    return this.ends.end(id, user.id, dto);
  }

  /**
   * "Stay for now" (Date 06): stores an internal discomfort flag against the date and leaves it
   * active. Every call stores one more. 404 while the switch is off, 409 `date_not_active` once over.
   */
  @Post('dates/:id/discomfort')
  @ApiOperation({ operationId: 'flagDateDiscomfort' })
  @HttpCode(204)
  @ApiNoContentResponse()
  async discomfort(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<void> {
    await this.ends.flagDiscomfort(id, user.id);
  }

  /**
   * The caller has seen their outcome screen (any reason). On a called-off date (Date 11) this also
   * locks their Match again answer and fires `match_again_answered` once.
   */
  @Post('dates/:id/ended/seen')
  @ApiOperation({ operationId: 'markDateEndSeen' })
  @HttpCode(204)
  @ApiNoContentResponse()
  async markEndSeen(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<void> {
    await this.dates.markEndSeen(id, user.id);
  }

  /** Send a chat message: the text, with the selected chip's reason or none (Date 02). */
  @Post('dates/:id/chat')
  @ApiOperation({ operationId: 'sendDateChatMessage' })
  @HttpCode(201)
  @ApiCreatedResponse({ type: ChatMessageDto })
  async sendChat(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: SendChatMessageDto,
  ): Promise<ChatMessageDto> {
    const message = await this.dates.sendChatMessage(
      id,
      user.id,
      dto.reason ?? null,
      dto.body,
      dto.clientId ?? null,
    );
    // Just sent: the other person cannot have read it yet.
    return ChatMessageDto.from(message, user.id, null);
  }

  /**
   * I'm here (Date 03, SHOWUP-211): one location fix, checked on the server -- the date is active,
   * the tap is inside meet − 10 … meet + 30 (its client time counts within 60 s of the server's),
   * and within 50 m of the meeting point. 200 with the caller's `imHere`, also for a repeat of a
   * stored I'm here (nothing more is stored). 409 with a body `code` of `not_active`,
   * `outside_window`, `too_far` or `inaccurate` (accuracy worse than 100 m); nothing is stored and no distance is ever answered.
   */
  @Post('dates/:id/im-here')
  @ApiOperation({ operationId: 'tapImHere' })
  @HttpCode(200)
  @ApiOkResponse({ type: ImHereDto })
  async tapImHere(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CreateImHereDto,
  ): Promise<ImHereDto> {
    return (await this.imHere.tap(id, user.id, dto)).imHere;
  }

  /**
   * The caller's own code for the other person to scan: a signed token valid only for the other
   * person of this date, until its end (meet + 2 h). Never holds a location. Issued from meet − 10
   * on (also after + 30 until the end); 409 `outside_window` before that, `not_active` once over.
   */
  @Get('dates/:id/im-here/code')
  @ApiOperation({ operationId: 'getImHereCode' })
  @ApiOkResponse({ type: ImHereCodeDto })
  async imHereCode(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<ImHereCodeDto> {
    return this.imHere.code(id, user.id);
  }

  /**
   * A scan of the other person's code: both are confirmed and met for a fact, also after + 30 until
   * the date ends. A person already stored keeps their I'm here. 200 with the caller's `imHere`; 409
   * `not_active`, `outside_window` (before meet − 10) or `bad_code` (nothing stored).
   */
  @Post('dates/:id/im-here/scan')
  @ApiOperation({ operationId: 'scanImHereCode' })
  @HttpCode(200)
  @ApiOkResponse({ type: ImHereDto })
  async scanImHere(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ImHereScanDto,
  ): Promise<ImHereDto> {
    return (await this.imHere.scan(id, user.id, dto)).imHere;
  }

  /**
   * "{name} is here": the caller confirms the other person; the two met for a fact. No undo. 200 with
   * the caller's `imHere` (also on a repeat); 409 `not_active` or `not_yet_here` (the caller's own
   * I'm here comes first).
   */
  @Post('dates/:id/im-here/partner')
  @ApiOperation({ operationId: 'confirmPartnerImHere' })
  @HttpCode(200)
  @ApiOkResponse({ type: ImHereDto })
  async confirmPartnerImHere(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<ImHereDto> {
    return (await this.imHere.confirmPartner(id, user.id)).imHere;
  }

  /**
   * Cafes, bars and restaurants a date could move to (Date 05, SHOWUP-196), nearest first, measured
   * from the date's CURRENT meet place. `q` empty lists what is nearby; otherwise it searches.
   * `attribution` is `google` only when Google answered. 404 unknown date, 403 not yours, 409 when the
   * date has no meet place with a location to measure from, 503 when places cannot be fetched.
   */
  @Get('dates/:id/change/places')
  @ApiOperation({ operationId: 'listChangePlaces' })
  @ApiOkResponse({ type: ChangePlacesDto })
  async changePlaces(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Query() query: ChangePlacesQueryDto,
  ): Promise<ChangePlacesDto> {
    return this.places.listFor(id, user.id, query.q);
  }

  /**
   * Suggest a new meet time or place (Date 05). The binding values do not change until the other
   * person agrees. 404 unknown date, 403 not yours, 400 a missing value or a non-public place, 409 past
   * meet - 0:45, once either person is here (I'm here), for a time outside the slots or for the current place, 503 when
   * places cannot be fetched. A resend of a `clientId` answers 201 with the stored suggestion.
   */
  @Post('dates/:id/suggestions')
  @ApiOperation({ operationId: 'suggestDateChange' })
  @HttpCode(201)
  @ApiCreatedResponse({ type: ChangeSuggestionDto })
  async suggestChange(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: SuggestChangeDto,
  ): Promise<ChangeSuggestionDto> {
    return this.changes.suggest(id, user.id, dto);
  }

  /**
   * `I agree` to the other person's pending suggestion (Date 05): it becomes the binding time or
   * place. 409 when it is not pending any more (replaced, expired, agreed), is your own, or someone has
   * arrived; the phone re-reads and shows the real state.
   */
  @Post('dates/:id/suggestions/:sid/agree')
  @ApiOperation({ operationId: 'agreeDateChange' })
  @HttpCode(200)
  @ApiOkResponse({ type: ChangeSuggestionDto })
  async agreeChange(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('sid', ParseUUIDPipe) sid: string,
    @Body() dto: AgreeChangeDto,
  ): Promise<ChangeSuggestionDto> {
    return this.changes.agree(id, sid, user.id, dto);
  }

  /**
   * The date's change suggestions with their history, oldest first: the thread's cards and system
   * lines (`Meet time is now`, `No answer by`) are derived from it. Beside the chat read, so the
   * chat's own array response is unchanged.
   */
  @Get('dates/:id/suggestions')
  @ApiOperation({ operationId: 'listDateChangeSuggestions' })
  @ApiOkResponse({ type: [ChangeSuggestionDto] })
  async listChanges(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<ChangeSuggestionDto[]> {
    return this.changes.listFor(id, user.id);
  }
}

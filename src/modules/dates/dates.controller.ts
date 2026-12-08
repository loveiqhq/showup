import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
} from '@nestjs/common';
import { EndedOutcomeDto } from '../date-screen/dto/active-date.dto';
import {
  ApiBearerAuth,
  ApiBody,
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
import { ArrivalCheckInDto, CreateArrivalCheckInDto } from './dto/arrival.dto';
import { ArrivalCheckInsService } from './arrival-check-ins.service';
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
import { DateEndService } from './date-end.service';
import { EndDateDto } from './dto/end-date.dto';
import { DatesService } from './dates.service';

@ApiTags('dates')
@ApiBearerAuth()
@Controller()
export class DatesController {
  constructor(
    private readonly dates: DatesService,
    private readonly arrivals: ArrivalCheckInsService,
    private readonly imHere: ImHereService,
    private readonly places: PlacesService,
    private readonly changes: ChangeSuggestionsService,
    private readonly ends: DateEndService,
    private readonly cancels: DateCancelService,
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
   * Cancel a date from the red link (Date 07): a no-show for the canceller, a permanent pair block,
   * the match told. Body `{}`; an old `reason` is accepted and ignored.
   */
  @Post('dates/:id/cancel')
  @ApiOperation({ operationId: 'cancelDate' })
  @ApiBody({ type: CancelDateDto, required: false })
  @HttpCode(200)
  @ApiOkResponse({ type: EndedOutcomeDto })
  async cancel(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<EndedOutcomeDto> {
    return this.cancels.cancel(id, user.id);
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
   * Ends the date for both people from the chat (Date 02, frame F). 409 unless the date is still on and
   * an "I can't make it today" message is in its thread. The caller then sees G.
   */
  @Post('dates/:id/end-in-chat')
  @ApiOperation({ operationId: 'endDateInChat' })
  @HttpCode(200)
  @ApiOkResponse({ type: EndedOutcomeDto })
  async endInChat(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<EndedOutcomeDto> {
    return this.dates.endInChat(id, user.id);
  }

  /**
   * Ends the date for both people from the Date screen (Date 06, SHOWUP-197): we met, my date is not
   * showing up, or I do not feel comfortable. 200 with the outcome; 409 with a body `code` of
   * `date_not_active` (over already, or the other person got there first), `before_meet` (a no-show
   * before the agreed time) or `not_checked_in` (a no-show or uncomfortable end without a committed
   * check-in); 404 while `DATE_ENDS_ENABLED` is off.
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

  /** The caller has seen their outcome screen, G or H, for a date ended in the chat (Date 02). */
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

  /** "I'm here" (Date 03): store the caller's arrival, private and undoable until it is committed. */
  @Post('dates/:id/arrival')
  @ApiOperation({ operationId: 'createArrivalCheckIn' })
  @HttpCode(201)
  @ApiCreatedResponse({ type: ArrivalCheckInDto })
  async createArrival(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CreateArrivalCheckInDto,
  ): Promise<ArrivalCheckInDto> {
    const row = await this.arrivals.create(id, user.id, dto);
    return {
      checkedInAt: row.checkedInAt.toISOString(),
      committed: row.committedAt !== null,
    };
  }

  /** Take the arrival back before Close. Idempotent; 409 once committed. */
  @Delete('dates/:id/arrival')
  @ApiOperation({ operationId: 'undoArrivalCheckIn' })
  @HttpCode(204)
  @ApiNoContentResponse()
  async undoArrival(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<void> {
    await this.arrivals.undo(id, user.id);
  }

  /** Close: commit the arrival and tell the match, once. 404 if there is none. */
  @Post('dates/:id/arrival/commit')
  @ApiOperation({ operationId: 'commitArrivalCheckIn' })
  @HttpCode(204)
  @ApiNoContentResponse()
  async commitArrival(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<void> {
    await this.arrivals.commit(id, user.id);
  }

  /**
   * I'm here (Date 03, SHOWUP-211): one location fix, checked on the server -- the date is active,
   * the tap is inside meet − 10 … meet + 30 (its client time counts within 60 s of the server's),
   * and within 50 m of the meeting point. 200 with the caller's `imHere`, also for a repeat of a
   * stored I'm here (nothing more is stored). 409 with a body `code` of `not_active`,
   * `outside_window` or `too_far`; nothing is stored and no distance is ever answered.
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
   * meet - 0:30, after a check-in, for a time outside the slots or for the current place, 503 when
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

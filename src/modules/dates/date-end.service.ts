import {
  ConflictException,
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectDataSource, InjectRepository } from '@nestjs/typeorm';
import { DataSource, Repository } from 'typeorm';

import { AnalyticsService } from '../analytics/analytics.service';
import {
  dateEndedEvent,
  problemStayFlaggedEvent,
} from '../analytics/events/date-events';
import type { EndedOutcomeDto } from '../date-screen/dto/active-date.dto';
import { Match } from '../matching/entities/match.entity';
import { MatchStatus, orderedUserPair } from '../matching/util/match';
import { NotificationDispatchService } from '../notifications/services/notification-dispatch.service';
import { Profile } from '../profiles/entities/profile.entity';
import { firstName } from '../search/util/search-profile';
import { EndDateDto } from './dto/end-date.dto';
import { DateDiscomfortFlag } from './entities/date-discomfort-flag.entity';
import {
  DatePairBlock,
  PAIR_BLOCK_UNCOMFORTABLE,
} from './entities/date-pair-block.entity';
import { DateImHere } from './entities/date-im-here.entity';
import { DateStatusChange } from './entities/date-status-change.entity';
import { DateEntity } from './entities/date.entity';
import {
  EndReason,
  type RefusalCode,
  dateEndsEnabled,
  endRefusal,
  minutesVsStart,
} from './util/date-end';
import { DateStatus } from './util/date-lifecycle';
import { ImHereMethod } from './util/im-here';

export const REFUSAL_TEXT: Record<RefusalCode, string> = {
  date_not_active: 'This date is no longer active',
  before_meet: 'The date can be ended from the agreed meet time',
  before_no_show_time:
    'A no-show can be reported only from 10 minutes after the agreed meet time',
  met_for_a_fact: "You two met for a fact, so a no-show can't be reported",
  not_checked_in: "Tap I'm here first, so we can confirm you were there",
  checked_in:
    "You have tapped I'm here, so this date can no longer be cancelled",
  cancel_link_gone: 'Cancel my date is no longer available for this date',
};

/** A 409 whose body carries the refusal `code` (and `error`, as the repo's other coded errors do). */
export function refusalException(code: string, message: string) {
  return new ConflictException({
    statusCode: 409,
    code,
    error: code,
    message,
  });
}

/**
 * Date 06, end the date and report a problem (SHOWUP-197).
 *
 * ONE ENDS IT, THE FIRST WINS. An end runs in one transaction under a row lock on the date
 * (`SELECT ... FOR UPDATE`) with a conditional status update, as `ChangeSuggestionsService.agree`
 * does, so two taps, or an end and a cancel, serialise and the loser gets 409 `date_not_active`.
 * It stores how the date ended and whether each person was confirmed at that moment (a stored I'm
 * here, `date_im_here`, Date 03), and closes the
 * pair's match; it moves nobody's Show-up Rate (epic rule 6). `date_ended` is sent once, after the
 * commit, and never for a refused or failed end.
 */
@Injectable()
export class DateEndService {
  private readonly logger = new Logger(DateEndService.name);

  constructor(
    @InjectDataSource() private readonly db: DataSource,
    @InjectRepository(DateEntity)
    private readonly dates: Repository<DateEntity>,
    @InjectRepository(DateDiscomfortFlag)
    private readonly flags: Repository<DateDiscomfortFlag>,
    @InjectRepository(Profile)
    private readonly profiles: Repository<Profile>,
    private readonly analytics: AnalyticsService,
    private readonly config: ConfigService,
    private readonly dispatch: NotificationDispatchService,
  ) {}

  /** The `DATE_ENDS_ENABLED` switch (R1). Off, the routes answer 404. */
  endsEnabled(): boolean {
    return dateEndsEnabled({
      flag: this.config.get<string>('DATE_ENDS_ENABLED'),
      nodeEnv: this.config.get<string>('app.env'),
    });
  }

  /**
   * End the date for both people. 404 when the switch is off or the date is unknown, 403 when the
   * caller is not on it, 409 with `date_not_active` / `not_checked_in` / `before_meet` / `before_no_show_time` / `met_for_a_fact` (R5).
   */
  async end(
    dateId: string,
    userId: string,
    dto: EndDateDto,
    now: Date = new Date(),
  ): Promise<EndedOutcomeDto> {
    this.assertEnabled();
    await this.participantDate(dateId, userId);

    const done = await this.db.transaction(async (em) => {
      const locked = await em.findOne(DateEntity, {
        where: { id: dateId },
        lock: { mode: 'pessimistic_write' },
      });
      if (!locked) throw new NotFoundException('Date not found');
      const partnerId =
        locked.userAId === userId ? locked.userBId : locked.userAId;
      // "Checked in" now means confirmed: a stored I'm here (Date 03, R3). End date needs your own.
      // One read gives both questions: who is confirmed, and whether the two met for a fact.
      const here = await em.find(DateImHere, {
        where: { dateId },
        select: { userId: true, met: true },
      });
      const enderCheckedIn = here.some((r) => r.userId === userId);
      const partnerCheckedIn = here.some((r) => r.userId === partnerId);
      const met = here.some((r) => r.met);

      const refusal = endRefusal({
        status: locked.status,
        now,
        meetAt: locked.scheduledAt,
        reason: dto.reason,
        enderCheckedIn,
        met,
      });
      if (refusal !== null) {
        throw refusalException(refusal, REFUSAL_TEXT[refusal]);
      }

      // Yes, we met and Head out now confirm the other person (14 Dec 2026): both stand confirmed
      // whether or not they tapped. A no-show end confirms nobody.
      const confirmsPartner =
        !partnerCheckedIn &&
        (dto.reason === EndReason.Met ||
          dto.reason === EndReason.Uncomfortable);
      const ended = await em.update(
        DateEntity,
        { id: dateId, status: DateStatus.Confirmed },
        {
          status: DateStatus.Ended,
          endedById: userId,
          endedAt: now,
          endReason: dto.reason,
          endEntry: dto.entry,
          enderCheckedIn,
          partnerCheckedIn,
          endMetConfirmed: met,
          endConfirmedPartner: confirmsPartner,
        },
      );
      if (!ended.affected) {
        throw refusalException('date_not_active', REFUSAL_TEXT.date_not_active);
      }
      if (confirmsPartner) {
        // Not a Date 03 tap: no event and no push. DO NOTHING keeps a stored row untouched (a fact stands).
        await em
          .createQueryBuilder()
          .insert()
          .into(DateImHere)
          .values({
            dateId,
            userId: partnerId,
            method: ImHereMethod.Partner,
            met: false,
            confirmedById: userId,
          })
          .orIgnore()
          .execute();
      }
      if (dto.reason === EndReason.Uncomfortable) {
        const [userLow, userHigh] = orderedUserPair(
          locked.userAId,
          locked.userBId,
        );
        await em
          .createQueryBuilder()
          .insert()
          .into(DatePairBlock)
          .values({
            userLow,
            userHigh,
            dateId,
            reason: PAIR_BLOCK_UNCOMFORTABLE,
          })
          .orIgnore()
          .execute();
      }
      // The pair's match ends with the date, so Search, Likes and Instant stop reading "has a date"
      // (Date 02's end does the same). Dates are saved with no match id, so the pair finds it.
      const [userAId, userBId] = orderedUserPair(
        locked.userAId,
        locked.userBId,
      );
      await em.update(
        Match,
        { userAId, userBId, status: MatchStatus.Active },
        { status: MatchStatus.Cancelled },
      );
      await em.save(
        em.create(DateStatusChange, {
          dateId,
          fromStatus: DateStatus.Confirmed,
          toStatus: DateStatus.Ended,
          changedByUserId: userId,
        }),
      );
      return { locked, partnerId, enderCheckedIn, partnerCheckedIn, met };
    });

    void this.analytics.trackServerEvent({
      userId,
      ...dateEndedEvent({
        dateId,
        endReason: dto.reason,
        entry: dto.entry,
        checkedInCount:
          Number(done.enderCheckedIn) + Number(done.partnerCheckedIn),
        enderCheckedIn: done.enderCheckedIn,
        partnerCheckedIn: done.partnerCheckedIn,
        metConfirmed: done.met,
        minutesVsStart: minutesVsStart(done.locked.scheduledAt, now),
      }),
    });

    const [profile, self] = await Promise.all([
      this.profiles.findOne({ where: { userId: done.partnerId } }),
      this.profiles.findOne({ where: { userId } }),
    ]);
    try {
      await this.dispatch.sendPush(
        done.partnerId,
        'date_partner_ended',
        { name: firstName(self?.displayName ?? null) },
        { type: 'date_partner_ended', dateId },
      );
    } catch (error) {
      // The end is committed; a failed push must not undo or fail it.
      this.logger.warn(
        `End push failed for date ${dateId}: ${
          error instanceof Error ? error.name : 'unknown error'
        }`,
      );
    }
    return {
      dateId,
      name: firstName(profile?.displayName ?? null),
      endedByYou: true,
      reason: dto.reason,
    };
  }

  /**
   * "Stay for now": an internal flag against the date, one row per tap (evidence for flow 10). The
   * date stays active. 404 when the switch is off, 409 `date_not_active` once it is over, and 409
   * `not_checked_in` without the caller's own I'm here: L is only reachable after it (K before), so
   * without this anyone on a date could post unlimited flags past the app.
   */
  async flagDiscomfort(
    dateId: string,
    userId: string,
    now: Date = new Date(),
  ): Promise<void> {
    this.assertEnabled();
    const date = await this.participantDate(dateId, userId);
    if (date.status !== DateStatus.Confirmed) {
      throw refusalException('date_not_active', REFUSAL_TEXT.date_not_active);
    }
    if (
      !(await this.db.manager.exists(DateImHere, { where: { dateId, userId } }))
    ) {
      throw refusalException('not_checked_in', REFUSAL_TEXT.not_checked_in);
    }
    await this.flags.save(this.flags.create({ dateId, userId }));
    void this.analytics.trackServerEvent({
      userId,
      ...problemStayFlaggedEvent(dateId, minutesVsStart(date.scheduledAt, now)),
    });
  }

  private assertEnabled(): void {
    if (!this.endsEnabled()) throw new NotFoundException();
  }

  private async participantDate(
    dateId: string,
    userId: string,
  ): Promise<DateEntity> {
    const date = await this.dates.findOne({ where: { id: dateId } });
    if (!date) throw new NotFoundException('Date not found');
    if (date.userAId !== userId && date.userBId !== userId) {
      throw new ForbiddenException('You are not part of this date');
    }
    return date;
  }
}

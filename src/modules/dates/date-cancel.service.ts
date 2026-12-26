import {
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { InjectDataSource, InjectRepository } from '@nestjs/typeorm';
import { DataSource, EntityManager, Repository } from 'typeorm';

import { AnalyticsService } from '../analytics/analytics.service';
import { dateCancelledEvent } from '../analytics/events/date-events';
import type { EndedOutcomeDto } from '../date-screen/dto/active-date.dto';
import { Match } from '../matching/entities/match.entity';
import { MatchStatus, orderedUserPair } from '../matching/util/match';
import { NotificationDispatchService } from '../notifications/services/notification-dispatch.service';
import { Profile } from '../profiles/entities/profile.entity';
import { firstName } from '../search/util/search-profile';
import {
  DateEndService,
  REFUSAL_TEXT,
  refusalException,
} from './date-end.service';
import {
  DatePairBlock,
  PAIR_BLOCK_CANCEL_MY_DATE,
} from './entities/date-pair-block.entity';
import { DateCallOff } from './entities/date-call-off.entity';
import { DateChatMessage } from './entities/date-chat-message.entity';
import { DateStatusChange } from './entities/date-status-change.entity';
import { DateEntity } from './entities/date.entity';
import { confirmedUserIds } from './im-here-confirmed';
import { cancelLinkGoneCauseFor } from './util/cancel-link';
import {
  CANCEL_MESSAGE_MAX,
  CancelEntry,
  cancelRefusal,
  hoursNotice,
} from './util/date-cancel';
import { DateStatus } from './util/date-lifecycle';
import { ChatReason } from './util/pre-date-chat';

/** The cancel message of an expired call-off when the requester's message had no text of its own. */
const CANT_MAKE_IT_TEXT = "I can't make it today";

/**
 * Date 07, Cancel my date (SHOWUP-214): the red link.
 *
 * ONE TRANSACTION UNDER A ROW LOCK, as `DateEndService.end` does: the first of two simultaneous
 * cancels (or an end and a cancel) wins; the rest get 409 `date_not_active` and fire nothing. Refused
 * in order: not active, the canceller has a stored I'm here (`checked_in`), the canceller suggested a
 * time or sent "I can't make it today" (`cancel_link_gone`, read with the Date screen's own
 * predicates). On success the date is `cancelled` with its entry, the trimmed message and both I'm
 * here states, the pair gets a permanent block, open suggestions close and the match is closed. The
 * chat and the + 2 h switch follow the status. `date_cancelled` and the match's push go out once,
 * after the commit. The message is never logged or sent to analytics.
 */
@Injectable()
export class DateCancelService {
  private readonly logger = new Logger(DateCancelService.name);

  constructor(
    @InjectDataSource() private readonly db: DataSource,
    @InjectRepository(DateEntity)
    private readonly dates: Repository<DateEntity>,
    @InjectRepository(Profile)
    private readonly profiles: Repository<Profile>,
    private readonly analytics: AnalyticsService,
    private readonly dispatch: NotificationDispatchService,
    private readonly ends: DateEndService,
  ) {}

  /** 404 when the switch is off or the date is unknown, 403 for a stranger, 409 `date_not_active | checked_in | cancel_link_gone`. */
  async cancel(
    dateId: string,
    userId: string,
    dto: { message: string; entry?: CancelEntry },
    now: Date = new Date(),
  ): Promise<EndedOutcomeDto> {
    if (!this.ends.endsEnabled()) throw new NotFoundException();
    const known = await this.dates.findOne({ where: { id: dateId } });
    if (!known) throw new NotFoundException('Date not found');
    if (known.userAId !== userId && known.userBId !== userId) {
      throw new ForbiddenException('You are not part of this date');
    }

    const done = await this.db.transaction(async (em) => {
      const locked = await em.findOne(DateEntity, {
        where: { id: dateId },
        lock: { mode: 'pessimistic_write' },
      });
      if (!locked) throw new NotFoundException('Date not found');
      const partnerId =
        locked.userAId === userId ? locked.userBId : locked.userAId;
      // Cancel is open until your own I'm here (Date 03, R3): a stored row in `date_im_here`.
      const confirmed = await confirmedUserIds(em, dateId);
      const cancellerCheckedIn = confirmed.has(userId);
      const partnerCheckedIn = confirmed.has(partnerId);

      const entry = dto.entry ?? CancelEntry.CancelLink;
      // The declined call-off card (Date 11) is the one way past a gone link: only for the requester
      // of a request the other person kept. Anyone else sending `calloff_card` finds the link gone.
      const linkGone =
        entry === CancelEntry.CalloffCard
          ? !(await em.exists(DateCallOff, {
              where: { dateId, requesterId: userId, answer: 'keep' },
            }))
          : (await cancelLinkGoneCauseFor(em, dateId, userId)) !== null;
      const refusal = cancelRefusal({
        status: locked.status,
        cancellerCheckedIn,
        linkGone,
      });
      if (refusal !== null) {
        throw refusalException(refusal, REFUSAL_TEXT[refusal]);
      }
      return this.applyCancel(em, locked, {
        userId,
        partnerId,
        entry,
        // From the declined card the message is the requester's own "I can't make it today" text, read
        // here, never the body: {name} reads what was said in the chat, whatever its length.
        message:
          entry === CancelEntry.CalloffCard
            ? await cantMakeItMessage(em, dateId, userId)
            : dto.message.trim(),
        now,
        cancellerCheckedIn,
        partnerCheckedIn,
      });
    });
    return this.afterCommit(dateId, userId, done);
  }

  /**
   * Date 11: a call-off request nobody answered by the meet time counts as the requester's cancel,
   * entry `calloff_expired`, the requester's own "I can't make it today" text as the message. Same
   * transaction shape and row lock as `cancel`, so it serialises with an Agree and with a cancel: the
   * first write wins and the loser sees `date_not_active` or finds the request answered, and nothing
   * is written twice. Skipped (false) when the date is no longer confirmed, the request is answered
   * or missing, it is not due, or the requester has a stored I'm here (they came: nothing to cancel).
   * `force` skips only the due check (the dev button).
   */
  async cancelExpiredCallOff(
    dateId: string,
    now: Date,
    opts: { force?: boolean } = {},
  ): Promise<boolean> {
    let requesterId = '';
    const done = await this.db.transaction(async (em) => {
      const locked = await em.findOne(DateEntity, {
        where: { id: dateId },
        lock: { mode: 'pessimistic_write' },
      });
      if (!locked || locked.status !== DateStatus.Confirmed) return null;
      const request = await em.findOne(DateCallOff, { where: { dateId } });
      if (
        !request ||
        request.answer !== null ||
        (!opts.force && now.getTime() < locked.scheduledAt.getTime())
      ) {
        return null;
      }
      const confirmed = await confirmedUserIds(em, dateId);
      if (confirmed.has(request.requesterId)) return null;
      const partnerId =
        locked.userAId === request.requesterId
          ? locked.userBId
          : locked.userAId;
      requesterId = request.requesterId;
      return this.applyCancel(em, locked, {
        userId: request.requesterId,
        partnerId,
        entry: CancelEntry.CalloffExpired,
        message: await cantMakeItMessage(em, dateId, request.requesterId),
        now,
        cancellerCheckedIn: false,
        partnerCheckedIn: confirmed.has(partnerId),
      });
    });
    if (!done) return false;
    await this.afterCommit(dateId, requesterId, done);
    return true;
  }

  /** The writes of a cancel, in the caller's transaction and under the date's row lock. */
  private async applyCancel(
    em: EntityManager,
    locked: DateEntity,
    c: {
      userId: string;
      partnerId: string;
      entry: CancelEntry;
      message: string;
      now: Date;
      cancellerCheckedIn: boolean;
      partnerCheckedIn: boolean;
    },
  ) {
    const { userId, partnerId, entry, message, now } = c;
    const { cancellerCheckedIn, partnerCheckedIn } = c;
    const dateId = locked.id;
    const notice = hoursNotice(now, locked.scheduledAt);

    const updated = await em.update(
      DateEntity,
      { id: dateId, status: DateStatus.Confirmed },
      {
        status: DateStatus.Cancelled,
        cancelledById: userId,
        cancelledAt: now,
        hoursNotice: notice,
        enderCheckedIn: cancellerCheckedIn,
        partnerCheckedIn,
        cancelEntry: entry,
        cancelMessage: message,
      },
    );
    if (!updated.affected) {
      throw refusalException('date_not_active', REFUSAL_TEXT.date_not_active);
    }
    // Open suggestions close with the date: the other person's pending "later time" would otherwise
    // sit pending forever (the expiry sweep reads confirmed dates only). No push, no event: the
    // cancel is the news. A call-off request is left as it is: the status ends it.
    await em.query(
      `UPDATE "date_change_suggestions"
            SET "status" = 'expired', "expired_at" = $2, "expired_binding_time" = $3,
                "expired_binding_place_name" =
                  (SELECT v."name" FROM "venues" v JOIN "dates" d ON d."venue_id" = v."id" WHERE d."id" = $1)
          WHERE "date_id" = $1 AND "status" = 'pending'`,
      [dateId, now, locked.scheduledAt],
    );
    const [userLow, userHigh] = orderedUserPair(locked.userAId, locked.userBId);
    await em
      .createQueryBuilder()
      .insert()
      .into(DatePairBlock)
      .values({
        userLow,
        userHigh,
        dateId,
        reason: PAIR_BLOCK_CANCEL_MY_DATE,
      })
      .orIgnore()
      .execute();
    await em.update(
      Match,
      { userAId: userLow, userBId: userHigh, status: MatchStatus.Active },
      { status: MatchStatus.Cancelled },
    );
    await em.save(
      em.create(DateStatusChange, {
        dateId,
        fromStatus: DateStatus.Confirmed,
        toStatus: DateStatus.Cancelled,
        changedByUserId: userId,
      }),
    );
    return {
      partnerId,
      notice,
      entry,
      noteChars: message.length,
      partnerCheckedIn,
    };
  }

  /** After the commit: `date_cancelled` and the match's push, once; a failed push never undoes the cancel. */
  private async afterCommit(
    dateId: string,
    userId: string,
    done: {
      partnerId: string;
      notice: number;
      entry: CancelEntry;
      noteChars: number;
      partnerCheckedIn: boolean;
    },
  ): Promise<EndedOutcomeDto> {
    void this.analytics.trackServerEvent({
      userId,
      ...dateCancelledEvent({
        dateId,
        hoursNotice: done.notice,
        entry: done.entry,
        noteChars: done.noteChars,
        partnerCheckedIn: done.partnerCheckedIn,
      }),
    });

    const [partner, self] = await Promise.all([
      this.profiles.findOne({ where: { userId: done.partnerId } }),
      this.profiles.findOne({ where: { userId } }),
    ]);
    try {
      await this.dispatch.sendPush(
        done.partnerId,
        'date_cancelled',
        { name: firstName(self?.displayName ?? null) },
        { type: 'date_cancelled', dateId },
      );
    } catch (error) {
      // The cancel is committed; a failed push must not undo or fail it.
      this.logger.warn(
        `Cancel push failed for date ${dateId}: ${
          error instanceof Error ? error.name : 'unknown error'
        }`,
      );
    }
    return {
      dateId,
      name: firstName(partner?.displayName ?? null),
      endedByYou: true,
      reason: 'cancelled',
      cancelEntry: done.entry,
    };
  }
}

/** The newest "I can't make it today" text `userId` sent on this date, capped to a cancel message's length. */
async function cantMakeItMessage(
  em: EntityManager,
  dateId: string,
  userId: string,
): Promise<string> {
  const sent = await em.findOne(DateChatMessage, {
    where: { dateId, senderId: userId, reason: ChatReason.CantMakeIt },
    order: { createdAt: 'DESC' },
    select: { body: true },
  });
  return (sent?.body?.trim() || CANT_MAKE_IT_TEXT).slice(0, CANCEL_MESSAGE_MAX);
}

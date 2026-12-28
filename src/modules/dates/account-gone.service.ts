import { Injectable, Logger } from '@nestjs/common';
import { InjectDataSource } from '@nestjs/typeorm';
import { DataSource } from 'typeorm';

import { AnalyticsService } from '../analytics/analytics.service';
import { dateEndedEvent } from '../analytics/events/date-events';
import { Match } from '../matching/entities/match.entity';
import {
  INELIGIBLE_USER_STATUSES,
  MatchStatus,
  orderedUserPair,
} from '../matching/util/match';
import { Profile } from '../profiles/entities/profile.entity';
import { firstName } from '../search/util/search-profile';
import { ModerationStanding } from '../safety/util/safety';
import { DateImHere } from './entities/date-im-here.entity';
import { DateStatusChange } from './entities/date-status-change.entity';
import { DateEntity } from './entities/date.entity';
import { accountGoneCase } from './util/date-close';
import { EndEntry, EndReason, minutesVsStart } from './util/date-end';
import { DateStatus } from './util/date-lifecycle';
import { TIMEOUT_SWEEP_LIMIT } from './util/date-timeout';

/**
 * Date 12 (SHOWUP-219): when an account is blocked or deleted, each date it is still on closes for the
 * remaining person, on that person's own facts. No review, no pair block, no push (its copy is the
 * notifications pass). The moderation block closes at once; the minute sweep catches every other way an
 * account goes (support, the store, a match made while the account was going).
 *
 * Same row lock and conditional update as Date 06's end, one transaction per date, so whichever end
 * lands first wins and a date already over is never touched.
 */
@Injectable()
export class AccountGoneService {
  private readonly logger = new Logger(AccountGoneService.name);

  constructor(
    @InjectDataSource() private readonly db: DataSource,
    private readonly analytics: AnalyticsService,
  ) {}

  /** The other person's first name on the date `userId` is still on, or null with no such date. */
  async activeDatePartner(userId: string): Promise<string | null> {
    const date = await this.db.getRepository(DateEntity).findOne({
      where: [
        { userAId: userId, status: DateStatus.Confirmed },
        { userBId: userId, status: DateStatus.Confirmed },
      ],
      order: { scheduledAt: 'DESC' },
    });
    if (!date) return null;
    const partner = await this.db.getRepository(Profile).findOne({
      where: { userId: date.userAId === userId ? date.userBId : date.userAId },
    });
    return firstName(partner?.displayName ?? null);
  }

  /** Close every date `goneId` is still on; returns how many it closed. */
  async closeDatesOf(goneId: string, now: Date = new Date()): Promise<number> {
    const rows = await this.db.query<Array<{ id: string }>>(
      `SELECT "id" FROM "dates"
        WHERE "status" = 'confirmed' AND ("user_a_id" = $1 OR "user_b_id" = $1)`,
      [goneId],
    );
    return this.closeAll(
      rows.map((r) => ({ id: r.id, gone_id: goneId })),
      now,
    );
  }

  /** The minute sweep: every open date one of whose accounts is gone. */
  async closeOrphaned(now: Date = new Date()): Promise<number> {
    const rows = await this.db.query<Array<{ id: string; gone_id: string }>>(
      `SELECT DISTINCT ON (d."id") d."id", u."id" AS "gone_id"
         FROM "dates" d
         JOIN "users" u ON u."id" IN (d."user_a_id", d."user_b_id")
        WHERE d."status" = 'confirmed'
          AND (u."status"::text = ANY($1::text[]) OR u."moderation_standing"::text = $2)
        ORDER BY d."id"
        LIMIT $3`,
      [
        INELIGIBLE_USER_STATUSES,
        ModerationStanding.Banned,
        TIMEOUT_SWEEP_LIMIT,
      ],
    );
    return this.closeAll(rows, now);
  }

  private async closeAll(
    rows: Array<{ id: string; gone_id: string }>,
    now: Date,
  ): Promise<number> {
    let closed = 0;
    for (const { id, gone_id } of rows) {
      try {
        if (await this.closeOne(id, gone_id, now)) closed += 1;
      } catch (error) {
        // One bad date must not stop the rest, nor the block itself; the sweep tries it again.
        this.logger.warn(
          `Account-gone close failed for date ${id}: ${
            error instanceof Error ? error.name : 'unknown error'
          }`,
        );
      }
    }
    return closed;
  }

  /** One date, through the real path; false when it is already over. The dev route calls it directly. */
  async closeOne(dateId: string, goneId: string, now: Date): Promise<boolean> {
    const done = await this.db.transaction(async (em) => {
      const locked = await em.findOne(DateEntity, {
        where: { id: dateId },
        lock: { mode: 'pessimistic_write' },
      });
      if (!locked || locked.status !== DateStatus.Confirmed) return null;
      const goneIsA = locked.userAId === goneId;
      const stayingId = goneIsA ? locked.userBId : locked.userAId;
      const here = await em.find(DateImHere, {
        where: { dateId },
        select: { userId: true, met: true },
      });
      const stayingHere = here.some((r) => r.userId === stayingId);
      const met = here.some((r) => r.met);
      const endCase = accountGoneCase({
        meetAt: locked.scheduledAt,
        now,
        youHere: stayingHere,
      });
      const ended = await em.update(
        DateEntity,
        { id: dateId, status: DateStatus.Confirmed },
        {
          status: DateStatus.Ended,
          // The gone account: it gets no outcome, and its own record for this date is not used.
          endedById: goneId,
          endedAt: now,
          endReason: EndReason.AccountGone,
          endEntry: EndEntry.AccountClosed,
          partnerCheckedIn: stayingHere,
          endMetConfirmed: met,
          ...(goneIsA ? { bEndCase: endCase } : { aEndCase: endCase }),
        },
      );
      if (!ended.affected) return null;
      // Open suggestions close with the date, as Date 07's cancel does; a call-off request and the
      // chat end with the status.
      await em.query(
        `UPDATE "date_change_suggestions"
            SET "status" = 'expired', "expired_at" = $2, "expired_binding_time" = $3,
                "expired_binding_place_name" =
                  (SELECT v."name" FROM "venues" v JOIN "dates" d ON d."venue_id" = v."id" WHERE d."id" = $1)
          WHERE "date_id" = $1 AND "status" = 'pending'`,
        [dateId, now, locked.scheduledAt],
      );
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
          changedByUserId: null,
        }),
      );
      return {
        stayingId,
        stayingHere,
        met,
        checkedInCount: new Set(here.map((r) => r.userId)).size,
        meetAt: locked.scheduledAt,
      };
    });
    if (!done) return false;

    // Sent as the REMAINING person's: the blocked account's id never reaches analytics.
    void this.analytics.trackServerEvent({
      userId: done.stayingId,
      ...dateEndedEvent({
        dateId,
        endReason: EndReason.AccountGone,
        entry: EndEntry.AccountClosed,
        checkedInCount: done.checkedInCount,
        partnerCheckedIn: done.stayingHere,
        metConfirmed: done.met,
        minutesVsStart: minutesVsStart(done.meetAt, now),
      }),
    });
    return true;
  }
}

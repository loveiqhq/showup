import {
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { InjectDataSource } from '@nestjs/typeorm';
import { DataSource, EntityManager } from 'typeorm';

import { AnalyticsService } from '../analytics/analytics.service';
import {
  calloffAnsweredEvent,
  calloffRequestedEvent,
  dateCalledOffEvent,
  matchAgainAnsweredEvent,
} from '../analytics/events/date-events';
import type {
  DateCallOffDto,
  EndedOutcomeDto,
} from '../date-screen/dto/active-date.dto';
import { Match } from '../matching/entities/match.entity';
import { MatchStatus, orderedUserPair } from '../matching/util/match';
import { firstName } from '../search/util/search-profile';
import { Profile } from '../profiles/entities/profile.entity';
import { DateCancelService } from './date-cancel.service';
import { REFUSAL_TEXT, refusalException } from './date-end.service';
import type {
  CallOffAnswerDto,
  CallOffAnswerResultDto,
  MatchAgainDto,
} from './dto/call-off.dto';
import { DateCallOff } from './entities/date-call-off.entity';
import { DateChatMessage } from './entities/date-chat-message.entity';
import { DateStatusChange } from './entities/date-status-change.entity';
import { DateEntity } from './entities/date.entity';
import { confirmedUserIds } from './im-here-confirmed';
import { minutesBeforeStart } from './util/coordinate-unlock';
import {
  callOffAnswerRefusal,
  callOffRequestRefusal,
  callOffViewOf,
  type CallOffRequestRefusal,
  type CallOffAnswerRefusal,
  type MatchAgainRefusal,
} from './util/call-off';
import { DateStatus } from './util/date-lifecycle';
import { ChatReason } from './util/pre-date-chat';

const TEXT: Record<
  CallOffRequestRefusal | CallOffAnswerRefusal | MatchAgainRefusal,
  string
> = {
  call_off_not_sender: 'Only the person who said they cannot make it can ask',
  call_off_exists: 'A request was already made for this date',
  call_off_closed: 'The meet time has come: it can no longer be called off',
  date_not_active: REFUSAL_TEXT.date_not_active,
  call_off_not_found: 'There is no request on this date',
  call_off_answered: 'This request was already answered',
  call_off_expired: 'The meet time has come: nobody answered in time',
  call_off_requester: 'You asked: the other person answers',
  match_again_closed: 'Your answer is final once you have left the screen',
  date_not_called_off: 'This date was not called off together',
};

const refuse = (code: keyof typeof TEXT) => refusalException(code, TEXT[code]);

/**
 * Date 11, Call it off together (SHOWUP-215).
 *
 * Every write runs in ONE TRANSACTION UNDER THE DATE'S ROW LOCK, as `DateCancelService.cancel`,
 * `DateEndService.end` and `DateTimeoutService.closeOne` do, so an Agree, an expiry and a cancel
 * serialise: the first write wins and the others get a 409 or find the date already over. Events go
 * out after the commit and never on a refused write. The meet time every rule reads is the date's
 * LATEST agreed one (the deadline stored at the request is a record), so an agreed later time moves
 * the deadline with it. The "I can't make it today" text is never logged or sent to analytics.
 */
@Injectable()
export class CallOffService {
  private readonly logger = new Logger(CallOffService.name);

  constructor(
    @InjectDataSource() private readonly db: DataSource,
    private readonly analytics: AnalyticsService,
    private readonly cancels: DateCancelService,
  ) {}

  /** 404 unknown date, 403 a stranger, 409 `call_off_not_sender | call_off_exists | call_off_closed | date_not_active`. */
  async request(
    dateId: string,
    userId: string,
    now: Date = new Date(),
  ): Promise<DateCallOffDto> {
    const stored = await this.db.transaction(async (em) => {
      const locked = await this.lockParticipant(em, dateId, userId);
      const [sent, exists] = await Promise.all([
        em.exists(DateChatMessage, {
          where: { dateId, senderId: userId, reason: ChatReason.CantMakeIt },
        }),
        em.exists(DateCallOff, { where: { dateId } }),
      ]);
      const refusal = callOffRequestRefusal({
        confirmed: locked.status === DateStatus.Confirmed,
        isSender: sent,
        exists,
        meetAt: locked.scheduledAt,
        now,
      });
      if (refusal) throw refuse(refusal);
      const row = await em.save(
        em.create(DateCallOff, {
          dateId,
          requesterId: userId,
          requestedAt: now,
          deadline: locked.scheduledAt,
        }),
      );
      return { row, meetAt: locked.scheduledAt };
    });
    void this.analytics.trackServerEvent({
      userId,
      ...calloffRequestedEvent(dateId, minutesBeforeStart(stored.meetAt, now)),
    });
    return callOffViewOf(stored.row, userId, stored.meetAt, now)!;
  }

  /**
   * Keep stores the answer and nothing else changes. Agree, in the same transaction: the date becomes
   * `called_off`, each person's I'm here at that moment is stored on the request, open time
   * suggestions close, and the pair's match ends so Search, Likes and Instant open at once. The chat
   * and the + 2 h close follow the status (both read `confirmed` only). No review, no pair block.
   */
  async answer(
    dateId: string,
    userId: string,
    dto: CallOffAnswerDto,
    now: Date = new Date(),
  ): Promise<CallOffAnswerResultDto> {
    let expiredUnswept = false;
    const done = await this.db
      .transaction(async (em) => {
        const locked = await this.lockParticipant(em, dateId, userId);
        const request = await em.findOne(DateCallOff, { where: { dateId } });
        const refusal = callOffAnswerRefusal({
          confirmed: locked.status === DateStatus.Confirmed,
          request,
          answererId: userId,
          meetAt: locked.scheduledAt,
          now,
        });
        expiredUnswept = refusal === 'call_off_expired';
        if (refusal) throw refuse(refusal);
        const row = request!;
        const minutesToDeadline = minutesBeforeStart(locked.scheduledAt, now);
        if (dto.answer === 'keep') {
          await em.update(
            DateCallOff,
            { id: row.id },
            { answer: 'keep', answerEntry: dto.entry, answeredAt: now },
          );
          return {
            kind: 'keep' as const,
            row: { ...row, answer: 'keep' as const, answeredAt: now },
            locked,
            minutesToDeadline,
          };
        }

        const confirmed = await confirmedUserIds(em, dateId);
        const requesterCheckedIn = confirmed.has(row.requesterId);
        const partnerCheckedIn = confirmed.has(userId);
        const moved = await em.update(
          DateEntity,
          { id: dateId, status: DateStatus.Confirmed },
          { status: DateStatus.CalledOff, endedAt: now },
        );
        if (!moved.affected) throw refuse('date_not_active');
        await em.update(
          DateCallOff,
          { id: row.id },
          {
            answer: 'agree',
            answerEntry: dto.entry,
            answeredAt: now,
            requesterCheckedIn,
            partnerCheckedIn,
          },
        );
        // Open suggestions close with the date, as a cancel's do: nobody can agree to a later time of
        // a date that is over. No push, no event.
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
            toStatus: DateStatus.CalledOff,
            changedByUserId: userId,
          }),
        );
        return {
          kind: 'agree' as const,
          row,
          locked,
          minutesToDeadline,
          requesterCheckedIn,
          partnerCheckedIn,
        };
      })
      .catch(async (error: unknown) => {
        // The meet time has come but the minute sweep has not run yet: run it for this date now, so the
        // refetch after this 409 already finds the requester's cancel (frame L for them), never a gap.
        if (expiredUnswept) {
          // Best effort: the sweep retries within a minute, and the client must still get its 409.
          await this.cancels
            .cancelExpiredCallOff(dateId, now)
            .catch((e: unknown) =>
              this.logger.warn(
                `Call-off expiry on answer failed for date ${dateId}: ${
                  e instanceof Error ? e.name : 'unknown error'
                }`,
              ),
            );
        }
        throw error;
      });

    void this.analytics.trackServerEvent({
      userId,
      ...calloffAnsweredEvent({
        dateId,
        answer: dto.answer,
        entry: dto.entry,
        minutesToDeadline: done.minutesToDeadline,
      }),
    });
    if (done.kind === 'keep') {
      return {
        callOff: callOffViewOf(done.row, userId, done.locked.scheduledAt, now)!,
      };
    }
    void this.analytics.trackServerEvent({
      userId: done.row.requesterId,
      ...dateCalledOffEvent({
        dateId,
        requesterCheckedIn: done.requesterCheckedIn,
        partnerCheckedIn: done.partnerCheckedIn,
        minutesBeforeStart: done.minutesToDeadline,
      }),
    });
    const requesterId = done.row.requesterId;
    return {
      ended: await this.calledOffOutcome(
        done.locked,
        userId,
        userId === requesterId
          ? done.requesterCheckedIn
          : done.partnerCheckedIn,
        null,
      ),
    };
  }

  /**
   * Match again (J / K): the caller's private answer, stored on every tap and changeable until they
   * mark the outcome seen (`lockMatchAgain`), final after. 409 `date_not_called_off` for any other
   * date, `match_again_closed` once locked. Nothing is returned and the other person's answer is
   * never read back.
   */
  async matchAgain(
    dateId: string,
    userId: string,
    dto: MatchAgainDto,
  ): Promise<void> {
    await this.db.transaction(async (em) => {
      const locked = await this.lockParticipant(em, dateId, userId);
      if (locked.status !== DateStatus.CalledOff) {
        throw refuse('date_not_called_off');
      }
      const row = await em.findOne(DateCallOff, { where: { dateId } });
      if (!row) throw refuse('date_not_called_off');
      const mine = row.requesterId === userId;
      const lockedAt = mine
        ? row.requesterMatchAgainLockedAt
        : row.partnerMatchAgainLockedAt;
      const seen =
        locked.userAId === userId ? locked.aEndSeenAt : locked.bEndSeenAt;
      if (lockedAt !== null || seen !== null)
        throw refuse('match_again_closed');
      await em.update(
        DateCallOff,
        { id: row.id },
        mine
          ? { requesterMatchAgain: dto.answer }
          : { partnerMatchAgain: dto.answer },
      );
    });
  }

  /**
   * The caller left the J / K screen (`ended/seen`): their stored Match again answer is final and
   * `match_again_answered` fires ONCE, with it. No answer fires nothing. The conditional update only a
   * still-unlocked, answered row passes makes it once per person however often this runs.
   */
  async lockMatchAgain(
    dateId: string,
    userId: string,
    now: Date = new Date(),
  ): Promise<void> {
    const [rows] = await this.db.query<
      [Array<{ requester: boolean; answer: 'yes' | 'no' }>, number]
    >(
      `UPDATE "date_call_offs"
          SET "requester_match_again_locked_at" = CASE WHEN "requester_id" = $2 THEN $3 ELSE "requester_match_again_locked_at" END,
              "partner_match_again_locked_at"   = CASE WHEN "requester_id" = $2 THEN "partner_match_again_locked_at" ELSE $3 END
        WHERE "date_id" = $1
          AND (
            ("requester_id" = $2 AND "requester_match_again" IS NOT NULL AND "requester_match_again_locked_at" IS NULL)
            OR ("requester_id" <> $2 AND "partner_match_again" IS NOT NULL AND "partner_match_again_locked_at" IS NULL)
          )
        RETURNING ("requester_id" = $2) AS "requester",
                  CASE WHEN "requester_id" = $2 THEN "requester_match_again" ELSE "partner_match_again" END AS "answer"`,
      [dateId, userId, now],
    );
    for (const r of rows) {
      void this.analytics.trackServerEvent({
        userId,
        ...matchAgainAnsweredEvent(dateId, r.answer),
      });
    }
  }

  /**
   * The expiry sweep: every confirmed date whose agreed meet time has come with a request nobody
   * answered and whose requester is not here, cancelled as the requester's cancel (Date 07's rules).
   * Returns how many it cancelled. Idempotent: each date goes through its own locked transaction.
   */
  async expireDue(now: Date = new Date(), limit = 100): Promise<number> {
    const candidates: Array<{ id: string }> = await this.db.query(
      `SELECT d."id"
         FROM "dates" d
         JOIN "date_call_offs" c ON c."date_id" = d."id"
        WHERE d."status" = 'confirmed' AND c."answer" IS NULL AND d."scheduled_at" <= $1
          AND NOT EXISTS (SELECT 1 FROM "date_im_here" h WHERE h."date_id" = d."id" AND h."user_id" = c."requester_id")
        ORDER BY d."scheduled_at"
        LIMIT $2`,
      [now, limit],
    );
    let expired = 0;
    for (const { id } of candidates) {
      try {
        if (await this.cancels.cancelExpiredCallOff(id, now)) expired += 1;
      } catch (error) {
        // One bad date must not stop the rest. The id and the error name only.
        this.logger.warn(
          `Call-off expiry failed for date ${id}: ${
            error instanceof Error ? error.name : 'unknown error'
          }`,
        );
      }
    }
    if (expired > 0) this.logger.log(`Expired ${expired} call-off request(s)`);
    return expired;
  }

  /** The viewer's `called_off` outcome, as `GET /me/date` would return it (also the Agree's reply). */
  private async calledOffOutcome(
    date: DateEntity,
    viewerId: string,
    youWereHere: boolean,
    matchAgain: 'yes' | 'no' | null,
  ): Promise<EndedOutcomeDto> {
    const partnerId = date.userAId === viewerId ? date.userBId : date.userAId;
    const profile = await this.db
      .getRepository(Profile)
      .findOne({ where: { userId: partnerId } });
    return {
      dateId: date.id,
      name: firstName(profile?.displayName ?? null),
      endedByYou: false,
      reason: 'called_off',
      meetAt: date.scheduledAt.toISOString(),
      youWereHere,
      ...(matchAgain ? { matchAgain } : {}),
    };
  }

  /** The date row under a write lock, for one of its two people: 404 unknown, 403 a stranger. */
  private async lockParticipant(
    em: EntityManager,
    dateId: string,
    userId: string,
  ): Promise<DateEntity> {
    const locked = await em.findOne(DateEntity, {
      where: { id: dateId },
      lock: { mode: 'pessimistic_write' },
    });
    if (!locked) throw new NotFoundException('Date not found');
    if (locked.userAId !== userId && locked.userBId !== userId) {
      throw new ForbiddenException('You are not part of this date');
    }
    return locked;
  }
}

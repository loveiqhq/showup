import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { InjectDataSource, InjectRepository } from '@nestjs/typeorm';
import { DataSource, Repository } from 'typeorm';

import { AnalyticsService } from '../analytics/analytics.service';
import {
  changeAgreedEvent,
  changeExpiredEvent,
  changeKeptEvent,
  changeSuggestedEvent,
  coordinateUnlockedEvent,
} from '../analytics/events/date-events';
import { NotificationDispatchService } from '../notifications/services/notification-dispatch.service';
import { NotificationsScheduler } from '../notifications/services/notifications.scheduler';
import { Profile } from '../profiles/entities/profile.entity';
import { isTimeZone } from '../search/util/search';
import { firstName } from '../search/util/search-profile';
import { DateChangeService } from './date-change.service';
import {
  AgreeChangeDto,
  ChangePendingDto,
  ChangeStateDto,
  ChangeSuggestionDto,
  SuggestChangeDto,
} from './dto/change.dto';
import { anyConfirmed } from './im-here-confirmed';
import {
  ChangeKind,
  ChangeStatus,
  DateChangeSuggestion,
} from './entities/date-change-suggestion.entity';
import { DateEntity } from './entities/date.entity';
import { sentTimeSuggestion } from './util/cancel-link';
import { changeDeadline } from './util/change-rules';
import {
  agreeRefusal,
  changeStateOf,
  clockLabel,
  keepRefusal,
  messagingOpenedAt,
  pickChangeRequest,
  replacesOf,
  suggestRefusal,
  toPendingDto,
  toSuggestionDto,
} from './util/change-suggestions';
import { minutesBeforeStart } from './util/coordinate-unlock';
import { DateStatus } from './util/date-lifecycle';
import { chatOpensAt, isUniqueViolation } from './util/pre-date-chat';

/**
 * The zone a push's `{deadline}` is written in. The server holds no zone for a person (the Date
 * screen reads the phone's `tz` per request, and the reminder job carries a clock string someone
 * else formatted), and a push has no request to read one from. The product runs in Berlin, so the
 * interim copy (R10) uses it; final copy moves this to the person's own zone.
 */
export const PUSH_TIME_ZONE = 'Europe/Berlin';

/** The pg driver answers UPDATE ... RETURNING as `[rows, count]`; unwrap it. */
function rowsOf<T>(result: unknown): T[] {
  if (Array.isArray(result) && Array.isArray(result[0])) {
    return result[0] as T[];
  }
  return result as T[];
}

/** Thrown inside `agree`'s transaction (nothing written yet) to answer a repeat with the stored row. */
class AlreadyAgreed extends Error {
  constructor(readonly row: DateChangeSuggestion) {
    super('Already agreed');
  }
}

/** Test seams for the dev routes; never set by a real request. */
export interface SuggestOptions {
  /** Dev only: the test match suggests a time that is not in the caller's free hours. */
  skipSlotCheck?: boolean;
}

/**
 * Suggest, agree, keep and expire a change of a date's meet time (Date 05, SHOWUP-196, SHOWUP-221). The
 * place never changes after the match.
 *
 * THE BINDING TIME NEVER MOVES UNTIL AGREED. A suggestion is a row; `dates.scheduled_at` changes only in
 * `agree`. All three writes lock the date row (`SELECT ... FOR UPDATE`) so two phones, or a suggestion
 * and an agree, serialise: the later suggestion replaces the earlier, and `I agree` on a replaced one is
 * a 409. Nothing here logs, tracks or pushes a place name, address, coordinate or distance.
 */
@Injectable()
export class ChangeSuggestionsService {
  private readonly logger = new Logger(ChangeSuggestionsService.name);

  constructor(
    @InjectDataSource() private readonly db: DataSource,
    @InjectRepository(DateChangeSuggestion)
    private readonly rows: Repository<DateChangeSuggestion>,
    @InjectRepository(DateEntity)
    private readonly dates: Repository<DateEntity>,
    @InjectRepository(Profile)
    private readonly profiles: Repository<Profile>,
    private readonly changes: DateChangeService,
    private readonly analytics: AnalyticsService,
    private readonly dispatch: NotificationDispatchService,
    private readonly scheduler: NotificationsScheduler,
  ) {}

  /**
   * Store a suggestion. 409 when the date is over, past meet - 0:45, once either person is here,
   * for a time that is not one of the match's slots, or for a counter (`answersId`) to a suggestion
   * that is no longer open; 400 for a missing time. A repeat of a `clientId` answers with the stored row and fires nothing.
   */
  async suggest(
    dateId: string,
    userId: string,
    dto: SuggestChangeDto,
    now: Date = new Date(),
    opts: SuggestOptions = {},
  ): Promise<ChangeSuggestionDto> {
    const date = await this.participantDate(dateId, userId);

    // Before any check: a resend of a Suggest that landed was made, even if the date has moved on.
    const sent = await this.sentBy(userId, dto.clientId);
    if (sent) {
      if (sent.dateId !== date.id) {
        throw new ConflictException('This suggestion id is already used');
      }
      return toSuggestionDto(sent, userId);
    }

    const tz = isTimeZone(dto.tz) ? dto.tz : 'UTC';
    const time = this.parsedTime(dto.time);

    const created = await this.db
      .transaction(async (em) => {
        const locked = await em.findOne(DateEntity, {
          where: { id: date.id },
          lock: { mode: 'pessimistic_write' },
        });
        if (!locked) throw new NotFoundException('Date not found');
        // The same tap sent twice at once: the first landed while this one waited for the lock. A counter's twin would
        // else be refused by the `answersId` check, which its first send has just settled.
        const twin = await em.findOne(DateChangeSuggestion, {
          where: {
            senderId: userId,
            clientId: dto.clientId,
            dateId: locked.id,
          },
        });
        if (twin) return { stored: twin };
        const refusal = suggestRefusal({
          status: locked.status,
          bindingAt: locked.scheduledAt,
          now,
          anyConfirmed: await anyConfirmed(em, locked.id),
        });
        if (refusal === 'ended') {
          throw new ConflictException('This date is over');
        }
        if (refusal === 'cutoff') {
          throw new ConflictException(
            'Changes close 45 minutes before the meet time',
          );
        }
        if (refusal === 'checked_in') {
          throw new ConflictException('Someone has already arrived');
        }

        // `Suggest another` answers one suggestion. Settled or replaced a moment earlier: rejected, so it
        // never silently replaces a newer one the person has not seen.
        if (dto.answersId) {
          const answered = await em.findOne(DateChangeSuggestion, {
            where: { id: dto.answersId, dateId: locked.id },
          });
          if (answered?.status !== ChangeStatus.Pending) {
            throw new ConflictException('This suggestion is no longer open');
          }
        }
        if (!opts.skipSlotCheck) {
          const slots = await this.changes.matchSlots(locked, userId, tz);
          if (!slots.some((s) => s.getTime() === time.getTime())) {
            throw new ConflictException('That time is not one of the slots');
          }
        }

        const replaced = rowsOf<{ sender_id: string }>(
          await em.query(
            `UPDATE "date_change_suggestions"
              SET "status" = 'replaced', "replaced_at" = $2
            WHERE "date_id" = $1 AND "kind" = 'time' AND "status" = 'pending'
        RETURNING "sender_id"`,
            [locked.id, now],
          ),
        );
        const deadline = changeDeadline(locked.scheduledAt);
        const [{ id }] = await em.query<Array<{ id: string }>>(
          `INSERT INTO "date_change_suggestions"
           ("date_id", "sender_id", "kind", "value_time", "was_time", "was_venue_id", "was_place_name",
            "deadline", "entry", "client_id", "created_at")
         VALUES ($1, $2, 'time', $3, $4, $5, (SELECT "name" FROM "venues" WHERE "id" = $5),
                 $6, $7::change_entry, $8, $9)
         RETURNING "id"`,
          [
            locked.id,
            userId,
            time,
            locked.scheduledAt,
            locked.venueId,
            deadline,
            dto.entry,
            dto.clientId,
            now,
          ],
        );
        const row = await em.findOneOrFail(DateChangeSuggestion, {
          where: { id },
        });
        return {
          row,
          replaces: replacesOf(replaced[0]?.sender_id ?? null, userId),
          bindingAt: locked.scheduledAt,
          receiverId:
            locked.userAId === userId ? locked.userBId : locked.userAId,
        };
      })
      .catch(async (error: unknown) => {
        // Two sends of one Suggest tap at once: the pre-check ran outside the lock, so the loser
        // reaches the (sender, client_id) index. Answer with the winner's row, like the chat does.
        const winner = isUniqueViolation(error)
          ? await this.sentBy(userId, dto.clientId)
          : null;
        if (winner) return { stored: winner };
        throw error;
      });

    if (created.stored) return toSuggestionDto(created.stored, userId);

    const { row, bindingAt } = created;
    void this.analytics.trackServerEvent({
      userId,
      ...changeSuggestedEvent({
        dateId: date.id,
        suggestionId: row.id,
        entry: dto.entry,
        replaces: created.replaces,
        offsetMin: Math.round((time.getTime() - bindingAt.getTime()) / 60_000),
        minutesToDeadline: Math.trunc(
          (row.deadline.getTime() - now.getTime()) / 60_000,
        ),
        minutesBeforeStart: minutesBeforeStart(bindingAt, now),
      }),
    });
    await this.pushSuggested(created.receiverId, userId, date.id, row.deadline);
    return toSuggestionDto(row, userId);
  }

  /**
   * `I agree` (R11, R12, R22): only the receiver of a pending suggestion. It moves
   * `dates.scheduled_at`, the one binding time everything reads.
   * 404 unknown, 403 not a participant, 409 when it is not pending any more (kept, replaced,
   * expired), is the caller's own or is past its deadline. Someone having arrived does
   * not refuse it: an open suggestion stays answerable until its deadline. The receiver agreeing
   * again to one they already agreed answers 200 with it (a lost response), firing nothing.
   */
  async agree(
    dateId: string,
    suggestionId: string,
    userId: string,
    dto: AgreeChangeDto,
    now: Date = new Date(),
  ): Promise<ChangeSuggestionDto> {
    await this.participantDate(dateId, userId);

    const done = await this.db
      .transaction(async (em) => {
        const locked = await em.findOne(DateEntity, {
          where: { id: dateId },
          lock: { mode: 'pessimistic_write' },
        });
        if (!locked) throw new NotFoundException('Date not found');
        const row = await em.findOne(DateChangeSuggestion, {
          where: { id: suggestionId, dateId, kind: ChangeKind.Time },
        });
        if (!row) throw new NotFoundException('Suggestion not found');
        if (locked.status !== DateStatus.Confirmed) {
          throw new ConflictException('This date is over');
        }
        const refusal = agreeRefusal({
          status: row.status,
          senderId: row.senderId,
          viewerId: userId,
          deadline: row.deadline,
          now,
        });
        if (refusal === 'already_agreed') throw new AlreadyAgreed(row);
        if (refusal !== null) {
          throw new ConflictException(
            {
              not_pending: 'This suggestion is no longer open',
              sender: 'You cannot agree to your own suggestion',
              expired: 'The time to answer has passed',
            }[refusal],
          );
        }

        const oldTime = locked.scheduledAt;
        const newTime = row.valueTime as Date;
        await em.update(DateEntity, { id: dateId }, { scheduledAt: newTime });
        let unlockedNow = false;
        // The chat was open by the old time and is unstamped: stamp it now. Without that, a later
        // meet time would shut a chat the two people were already writing in (R11).
        if (
          locked.coordinateUnlockedAt === null &&
          chatOpensAt(oldTime).getTime() <= now.getTime()
        ) {
          unlockedNow =
            rowsOf(
              await em.query(
                `UPDATE "dates" SET "coordinate_unlocked_at" = $2
                  WHERE "id" = $1 AND "coordinate_unlocked_at" IS NULL RETURNING "id"`,
                [dateId, now],
              ),
            ).length > 0;
        }

        // Conditional, so a concurrent expiry that got there first leaves this a 409, not two answers.
        const marked = rowsOf(
          await em.query(
            `UPDATE "date_change_suggestions" SET "status" = 'agreed', "answered_at" = $2
            WHERE "id" = $1 AND "status" = 'pending' RETURNING "id"`,
            [row.id, now],
          ),
        );
        if (marked.length === 0) {
          throw new ConflictException('This suggestion is no longer open');
        }
        return {
          row,
          oldTime,
          unlockedNow,
          users: [locked.userAId, locked.userBId],
        };
      })
      .catch((error: unknown) => {
        // The receiver's own agree again, its answer lost: the stored state, and nothing fires twice.
        if (error instanceof AlreadyAgreed) return error;
        throw error;
      });
    if (done instanceof AlreadyAgreed) return toSuggestionDto(done.row, userId);

    const { row, oldTime } = done;
    void this.analytics.trackServerEvent({
      userId,
      ...changeAgreedEvent({
        dateId,
        suggestionId: row.id,
        surface: dto.surface,
        secondsSinceSuggested: Math.trunc(
          (now.getTime() - row.createdAt.getTime()) / 1000,
        ),
        minutesToDeadline: Math.trunc(
          (row.deadline.getTime() - now.getTime()) / 60_000,
        ),
      }),
    });
    if (done.unlockedNow) {
      const event = coordinateUnlockedEvent(
        minutesBeforeStart(oldTime, now),
        'time',
      );
      for (const id of done.users) {
        void this.analytics.trackServerEvent({ userId: id, ...event });
      }
    }
    await this.rescheduleReminder(
      dateId,
      (row.valueTime as Date).getTime() - oldTime.getTime(),
    );
    await this.pushAgreed(row.senderId, userId, dateId);
    const fresh = await this.rows.findOneOrFail({ where: { id: row.id } });
    return toSuggestionDto(fresh, userId);
  }

  /**
   * `Keep the original` (SHOWUP-221): only the receiver of a pending suggestion. It closes as `kept`, the
   * binding time stays, and nothing else moves. `change_kept` once, on the accepted write; no push.
   * 404 unknown, 403 not a participant, 409 the date is over, it is the caller's own, or it is not
   * pending any more (agreed, kept, replaced, expired): the phone re-reads and shows its real state.
   */
  async keep(
    dateId: string,
    suggestionId: string,
    userId: string,
    now: Date = new Date(),
  ): Promise<ChangeSuggestionDto> {
    await this.participantDate(dateId, userId);
    const row = await this.db.transaction(async (em) => {
      const locked = await em.findOne(DateEntity, {
        where: { id: dateId },
        lock: { mode: 'pessimistic_write' },
      });
      if (!locked) throw new NotFoundException('Date not found');
      const found = await em.findOne(DateChangeSuggestion, {
        where: { id: suggestionId, dateId, kind: ChangeKind.Time },
      });
      if (!found) throw new NotFoundException('Suggestion not found');
      if (locked.status !== DateStatus.Confirmed) {
        throw new ConflictException('This date is over');
      }
      const refusal = keepRefusal({
        status: found.status,
        senderId: found.senderId,
        viewerId: userId,
        deadline: found.deadline,
        now,
      });
      if (refusal !== null) {
        throw new ConflictException(
          {
            not_pending: 'This suggestion is no longer open',
            sender: 'You cannot answer your own suggestion',
            expired: 'The time to answer has passed',
          }[refusal],
        );
      }
      // Conditional, as in `agree`: the expiry job does not take the date's lock.
      const kept = await em.update(
        DateChangeSuggestion,
        { id: found.id, status: ChangeStatus.Pending },
        { status: ChangeStatus.Kept, answeredAt: now },
      );
      if (!kept.affected) {
        throw new ConflictException('This suggestion is no longer open');
      }
      return em.findOneOrFail(DateChangeSuggestion, {
        where: { id: found.id },
      });
    });
    void this.analytics.trackServerEvent({
      userId,
      ...changeKeptEvent({
        dateId,
        suggestionId: row.id,
        secondsSinceSuggested: Math.trunc(
          (now.getTime() - row.createdAt.getTime()) / 1000,
        ),
        minutesToDeadline: Math.trunc(
          (row.deadline.getTime() - now.getTime()) / 60_000,
        ),
      }),
    });
    return toSuggestionDto(row, userId);
  }

  /**
   * Expires every pending suggestion past its deadline (R10, run once a minute). One conditional
   * UPDATE, so however many workers run it each row expires, and is reported, once; it snapshots the
   * binding that stayed. A replaced, agreed or kept row never matches. One `change_expired` per row (keyed
   * to its sender) and a push to both people. Returns how many expired.
   */
  async expireDue(now: Date = new Date()): Promise<number> {
    const expired = rowsOf<{
      id: string;
      date_id: string;
      sender_id: string;
      user_a_id: string;
      user_b_id: string;
    }>(
      await this.db.query(
        `UPDATE "date_change_suggestions" s
            SET "status" = 'expired', "expired_at" = $1,
                "expired_binding_time" = d."scheduled_at",
                "expired_binding_place_name" =
                  (SELECT v."name" FROM "venues" v WHERE v."id" = d."venue_id")
           FROM "dates" d
          WHERE d."id" = s."date_id" AND d."status" = 'confirmed'
            AND s."kind" = 'time' AND s."status" = 'pending' AND s."deadline" <= $1
      RETURNING s."id", s."date_id", s."sender_id", d."user_a_id", d."user_b_id"`,
        [now],
      ),
    );
    for (const r of expired) {
      void this.analytics.trackServerEvent({
        userId: r.sender_id,
        ...changeExpiredEvent(r.date_id, r.id),
      });
      for (const id of [r.user_a_id, r.user_b_id]) {
        await this.safely(r.date_id, () =>
          this.dispatch.sendPush(
            id,
            'date_change_expired',
            {},
            { type: 'date_change_expired', dateId: r.date_id },
          ),
        );
      }
    }
    return expired.length;
  }

  /**
   * The date's suggestions with their history, oldest first, for the chat thread (R9). Of the place
   * suggestions stored before SHOWUP-221 only a retired one shows (frame H); the rest are evidence.
   */
  async listFor(
    dateId: string,
    userId: string,
  ): Promise<ChangeSuggestionDto[]> {
    const date = await this.participantDate(dateId, userId);
    const now = new Date();
    const rows = await this.rows.find({
      where: [
        { dateId, kind: ChangeKind.Time },
        { dateId, status: ChangeStatus.Retired },
      ],
      order: { createdAt: 'ASC' },
    });
    return rows.map((r) =>
      toSuggestionDto(
        r,
        userId,
        messagingOpenedAt(r, date.coordinateUnlockedAt, now),
      ),
    );
  }

  /**
   * `change` and `changeRequest` for `GET /me/date` (R7, R8, R13). `slots` come from the match's
   * free hours in the viewer's zone.
   */
  async payloadFor(
    date: DateEntity,
    viewerId: string,
    tz: string,
  ): Promise<{
    change: ChangeStateDto;
    changeRequest: ChangePendingDto | null;
    suggestedTime: boolean;
  }> {
    const [rows, slots] = await Promise.all([
      this.rows.find({
        where: { dateId: date.id },
        order: { createdAt: 'ASC' },
      }),
      this.changes.matchSlots(date, viewerId, tz),
    ]);
    const change = changeStateOf({
      rows,
      viewerId,
      bindingAt: date.scheduledAt,
      slots,
    });
    const request = pickChangeRequest(rows, viewerId);
    return {
      change,
      changeRequest: request ? toPendingDto(request, viewerId) : null,
      // The viewer's first suggestion removes the link permanently, including after
      // replacement or expiry. Use the same rows that supplied the pending card.
      suggestedTime: sentTimeSuggestion(rows, viewerId),
    };
  }

  private async sentBy(
    userId: string,
    clientId: string,
  ): Promise<DateChangeSuggestion | null> {
    return this.rows.findOne({ where: { senderId: userId, clientId } });
  }

  private parsedTime(value: string | undefined): Date {
    const time = value ? new Date(value) : null;
    if (!time || Number.isNaN(time.getTime())) {
      throw new BadRequestException('A time suggestion needs a time');
    }
    return time;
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

  private async pushSuggested(
    receiverId: string,
    senderId: string,
    dateId: string,
    deadline: Date,
  ): Promise<void> {
    const name = await this.nameOf(senderId);
    await this.safely(dateId, () =>
      this.dispatch.sendPush(
        receiverId,
        'date_change_suggested',
        { name, deadline: clockLabel(deadline, PUSH_TIME_ZONE) },
        { type: 'date_change_suggested', dateId },
      ),
    );
  }

  private async pushAgreed(
    senderId: string,
    agreedById: string,
    dateId: string,
  ): Promise<void> {
    const name = await this.nameOf(agreedById);
    await this.safely(dateId, () =>
      this.dispatch.sendPush(
        senderId,
        'date_change_agreed',
        { name },
        { type: 'date_change_agreed', dateId },
      ),
    );
  }

  private async nameOf(userId: string): Promise<string> {
    try {
      const profile = await this.profiles.findOne({ where: { userId } });
      return firstName(profile?.displayName ?? null);
    } catch {
      return '';
    }
  }

  private async rescheduleReminder(
    dateId: string,
    shiftMs: number,
  ): Promise<void> {
    await this.safely(dateId, () =>
      this.scheduler.rescheduleDateReminder(dateId, shiftMs),
    );
  }

  /** The write is committed: a failed push or reschedule is logged by type and never undoes or fails it. */
  private async safely(
    dateId: string,
    send: () => Promise<unknown>,
  ): Promise<void> {
    try {
      await send();
    } catch (error) {
      this.logger.warn(
        `Change side effect failed for date ${dateId}: ${
          error instanceof Error ? error.name : 'unknown error'
        }`,
      );
    }
  }
}

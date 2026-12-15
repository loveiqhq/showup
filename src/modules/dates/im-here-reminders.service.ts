import { Injectable, Logger } from '@nestjs/common';
import { InjectDataSource, InjectRepository } from '@nestjs/typeorm';
import { DataSource, Repository } from 'typeorm';

import { NotificationDispatchService } from '../notifications/services/notification-dispatch.service';
import { Profile } from '../profiles/entities/profile.entity';
import { firstName } from '../search/util/search-profile';
import { DateEntity } from './entities/date.entity';
import {
  dueMeetRange,
  IM_HERE_REMINDER_KINDS,
  type ImHereReminderKind,
  REMINDER_NOTIFICATION,
} from './util/im-here-reminders';

/** At most this many reminders of one kind per run; the next minute's run takes the rest. */
export const REMINDER_SWEEP_LIMIT = 500;

/**
 * Claims the due reminders of one kind: every person of a confirmed date whose meet time is in range
 * and who has no stored I'm here and no reminder of this kind yet. The INSERT is the claim, so two
 * workers or two runs cannot both send one (`ON CONFLICT DO NOTHING` on the unique index). The
 * parameters in the SELECT list are cast: an untyped one there would be read as text.
 */
export const CLAIM_DUE_REMINDERS = `
  INSERT INTO "date_im_here_reminders" ("date_id", "user_id", "kind", "sent_at")
  SELECT d."id", p."user_id", $1::"im_here_reminder_kind", $4::timestamptz
    FROM "dates" d
    CROSS JOIN LATERAL (VALUES (d."user_a_id"), (d."user_b_id")) AS p("user_id")
   WHERE d."status" = 'confirmed'
     AND d."scheduled_at" > $2 AND d."scheduled_at" <= $3
     AND NOT EXISTS (
       SELECT 1 FROM "date_im_here" h
        WHERE h."date_id" = d."id" AND h."user_id" = p."user_id")
     AND NOT EXISTS (
       SELECT 1 FROM "date_im_here_reminders" r
        WHERE r."date_id" = d."id" AND r."user_id" = p."user_id" AND r."kind" = $1::"im_here_reminder_kind")
   ORDER BY d."scheduled_at"
   LIMIT $5
  ON CONFLICT ("date_id", "user_id", "kind") DO NOTHING
  RETURNING "date_id", "user_id"`;

/**
 * The I'm here reminders (Date 03, SHOWUP-211; spec R11), swept once a minute: `You can tap I’m here`
 * from meet − 10 and `Are you there? Tap I’m here` from meet + 5, once each per person per date, only
 * to a person with no stored I'm here on a date that is still confirmed. Copy is temporary until the
 * notifications pass.
 *
 * ONCE. A reminder is claimed (a row in `date_im_here_reminders`) before it is pushed; a push that
 * fails is not retried, so nobody is reminded twice. A failure for one person never stops the rest.
 */
@Injectable()
export class ImHereRemindersService {
  private readonly logger = new Logger(ImHereRemindersService.name);

  constructor(
    @InjectDataSource() private readonly db: DataSource,
    @InjectRepository(DateEntity)
    private readonly dates: Repository<DateEntity>,
    @InjectRepository(Profile)
    private readonly profiles: Repository<Profile>,
    private readonly dispatch: NotificationDispatchService,
  ) {}

  /** Sends every due reminder; returns how many were claimed (and so pushed or tried). */
  async sendDue(now: Date = new Date()): Promise<number> {
    let claimed = 0;
    for (const kind of IM_HERE_REMINDER_KINDS) {
      const { after, atOrBefore } = dueMeetRange(kind, now);
      const rows = normalise<{ date_id: string; user_id: string }>(
        await this.db.query<unknown>(CLAIM_DUE_REMINDERS, [
          kind,
          after,
          atOrBefore,
          now,
          REMINDER_SWEEP_LIMIT,
        ]),
      );
      for (const r of rows) {
        claimed += 1;
        await this.remind(kind, r.date_id, r.user_id);
      }
    }
    if (claimed > 0) this.logger.log(`Sent ${claimed} I'm here reminder(s)`);
    return claimed;
  }

  /** One reminder: the other person's first name and the date id, never a place or a time. */
  private async remind(
    kind: ImHereReminderKind,
    dateId: string,
    userId: string,
  ): Promise<void> {
    try {
      const date = await this.dates.findOne({ where: { id: dateId } });
      const partnerId = date
        ? date.userAId === userId
          ? date.userBId
          : date.userAId
        : null;
      const profile = partnerId
        ? await this.profiles.findOne({ where: { userId: partnerId } })
        : null;
      const type = REMINDER_NOTIFICATION[kind];
      await this.dispatch.sendPush(
        userId,
        type,
        { name: firstName(profile?.displayName ?? null) },
        { type, dateId },
      );
    } catch (error) {
      // Claimed, so it is not sent again. The date id and the error name only.
      this.logger.warn(
        `I'm here reminder failed for date ${dateId}: ${
          error instanceof Error ? error.name : 'unknown error'
        }`,
      );
    }
  }
}

/** The pg driver answers INSERT ... RETURNING as `[rows, count]` or as rows; unwrap it. */
function normalise<T>(result: unknown): T[] {
  if (Array.isArray(result) && Array.isArray(result[0])) {
    return result[0] as T[];
  }
  return (result ?? []) as T[];
}

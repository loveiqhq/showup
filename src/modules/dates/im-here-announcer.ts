import { Injectable, Logger } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';

import { AnalyticsService } from '../analytics/analytics.service';
import { arrivalConfirmedEvent } from '../analytics/events/date-events';
import { NotificationDispatchService } from '../notifications/services/notification-dispatch.service';
import { Profile } from '../profiles/entities/profile.entity';
import { firstName } from '../search/util/search-profile';
import type { DateEntity } from './entities/date.entity';
import { minutesVsStart } from './util/date-end';
import {
  confirmedFacts,
  type ImHereEntry,
  type ImHereMethod,
  type ImHereState,
} from './util/im-here';

/** What one I'm here write did, as far as its event and push need it (`ImHereOutcome`'s parts). */
export interface ImHereAnnouncement {
  /** The locked date row of the write: the ids and the latest agreed meet time. */
  date: Pick<DateEntity, 'id' | 'userAId' | 'userBId' | 'scheduledAt'>;
  /** Who called: the tapper, the scanner, or who confirmed the other. */
  callerId: string;
  /** The rows the write stored, in the order stored. */
  stored: ReadonlyArray<{ userId: string; method: ImHereMethod }>;
  /** The caller's block after the write. */
  imHere: { state: ImHereState; met: boolean; partnerHere: boolean };
  /** Where the GPS tap started (§41); null for a scan or a confirm. */
  entry: ImHereEntry | null;
  now: Date;
}

/**
 * After an I'm here write has COMMITTED (Date 03, SHOWUP-211; spec R11, R12): one
 * `arrival_confirmed` per person stored, and the `date_partner_here` push to the caller's other
 * person when anything was stored. A repeat stores nothing, so it fires nothing.
 *
 * NEVER FAILS THE WRITE. The fact is stored before this runs; a failed event or push is logged by
 * the error's name only (never a name, a place or an id of the other person) and swallowed.
 *
 * NOTHING LEAKS. The event carries ids of this date and the person it is about, the method, the
 * entry and minutes; the push carries the caller's first name and the date id. Never a coordinate,
 * an accuracy, a distance, the code or the other person's id.
 */
@Injectable()
export class ImHereAnnouncer {
  private readonly logger = new Logger(ImHereAnnouncer.name);

  constructor(
    private readonly analytics: AnalyticsService,
    private readonly dispatch: NotificationDispatchService,
    @InjectRepository(Profile)
    private readonly profiles: Repository<Profile>,
  ) {}

  async announce(a: ImHereAnnouncement): Promise<void> {
    if (a.stored.length === 0) return;
    const partnerId =
      a.date.userAId === a.callerId ? a.date.userBId : a.date.userAId;
    try {
      const minutes = minutesVsStart(a.date.scheduledAt, a.now);
      for (const fact of confirmedFacts({
        callerId: a.callerId,
        partnerId,
        stored: a.stored,
        state: a.imHere.state,
        partnerHere: a.imHere.partnerHere,
      })) {
        void this.analytics.trackServerEvent({
          userId: fact.userId,
          ...arrivalConfirmedEvent({
            dateId: a.date.id,
            method: fact.method,
            entry: a.entry,
            minutesVsStart: minutes,
            isFirst: fact.isFirst,
            bothConfirmed: fact.bothConfirmed,
            met: a.imHere.met,
          }),
        });
      }
    } catch (error) {
      this.warn('event', a.date.id, error);
    }
    try {
      const profile = await this.profiles.findOne({
        where: { userId: a.callerId },
      });
      await this.dispatch.sendPush(
        partnerId,
        'date_partner_here',
        { name: firstName(profile?.displayName ?? null) },
        { type: 'date_partner_here', dateId: a.date.id },
      );
    } catch (error) {
      this.warn('push', a.date.id, error);
    }
  }

  private warn(what: string, dateId: string, error: unknown): void {
    this.logger.warn(
      `I'm here ${what} failed for date ${dateId}: ${
        error instanceof Error ? error.name : 'unknown error'
      }`,
    );
  }
}

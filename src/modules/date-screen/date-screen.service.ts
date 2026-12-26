import { Injectable, Logger } from '@nestjs/common';
import { DataSource, In, IsNull, Not } from 'typeorm';

import { CheckInWindow } from '../check-ins/entities/check-in-window.entity';
import { ChangeSuggestionsService } from '../dates/change-suggestions.service';
import { DateTimeoutService } from '../dates/date-timeout.service';
import { ImHereService } from '../dates/im-here.service';
import { ShowUpRecordService } from '../dates/show-up-record.service';
import { sentCantMakeIt } from '../dates/util/cancel-link';
import { DateChatMessage } from '../dates/entities/date-chat-message.entity';
import { DateCallOff } from '../dates/entities/date-call-off.entity';
import { DateEntity } from '../dates/entities/date.entity';
import { callOffViewOf, canCallOffNow } from '../dates/util/call-off';
import { DateImHere } from '../dates/entities/date-im-here.entity';
import type { ImHereMethod } from '../dates/util/im-here';
import { DateStatus } from '../dates/util/date-lifecycle';
import { dateLocksUser } from '../dates/util/date-lock';
import { dateTimeoutEnabled, timeoutDue } from '../dates/util/date-timeout';
import { Profile } from '../profiles/entities/profile.entity';
import { SearchProfileDto } from '../search/dto/search.dto';
import { firstName } from '../search/util/search-profile';
import { SearchService } from '../search/search.service';
import { isTimeZone, meetDay } from '../search/util/search';
import { ConfigService } from '@nestjs/config';
import { dateEndsEnabled } from '../dates/util/date-end';
import { ActiveDateDto, EndedOutcomeDto } from './dto/active-date.dto';
import { endedOutcomeOf, toActiveDate, unreadOf } from './util/active-date';

const ENDED_STATUSES = [
  DateStatus.EndedInChat,
  DateStatus.CalledOff,
  DateStatus.Ended,
  DateStatus.Cancelled,
  DateStatus.TimedOut,
];

/**
 * The Date screen's reads (Date 01, SHOWUP-193).
 *
 * THE ACTIVE DATE IS THE MATCHING LOCK. A date is active for a person while it is confirmed and
 * they have not reviewed it -- exactly `dateLocksUser`, the rule that already keeps them out of
 * Search. Being on the Date screen and being locked out of Search can therefore never disagree.
 */
@Injectable()
export class DateScreenService {
  private readonly logger = new Logger(DateScreenService.name);

  constructor(
    private readonly db: DataSource,
    private readonly search: SearchService,
    private readonly changes: ChangeSuggestionsService,
    private readonly config: ConfigService,
    private readonly imHere: ImHereService,
    private readonly showUp: ShowUpRecordService,
    private readonly timeouts: DateTimeoutService,
  ) {}

  /** The `DATE_ENDS_ENABLED` switch (R1), read per request so a changed variable needs no rebuild. */
  endsEnabled(): boolean {
    return dateEndsEnabled({
      flag: this.config.get<string>('DATE_ENDS_ENABLED'),
      nodeEnv: this.config.get<string>('app.env'),
    });
  }

  /** The viewer's active date, newest first if (against the rules) there were two. */
  async activeDateRow(viewerId: string): Promise<DateEntity | null> {
    const rows = await this.db.getRepository(DateEntity).find({
      where: [
        { userAId: viewerId, status: DateStatus.Confirmed },
        { userBId: viewerId, status: DateStatus.Confirmed },
      ],
      order: { scheduledAt: 'DESC' },
    });
    return rows.find((d) => dateLocksUser(d, viewerId)) ?? null;
  }

  /** `GET /me/date`. Null when the viewer has no active date. */
  async activeDate(
    viewerId: string,
    zone: string | undefined,
    now: Date = new Date(),
  ): Promise<ActiveDateDto | null> {
    let date = await this.activeDateRow(viewerId);
    // Scans stop at +2 h. A foreground read can beat the once-a-minute Date 09
    // sweep, so use its locked, idempotent close and respect the same release switch.
    if (
      date &&
      timeoutDue(date.scheduledAt, now) &&
      dateTimeoutEnabled(this.config.get<string>('DATE_TIMEOUT_ENABLED'))
    ) {
      try {
        await this.timeouts.closeOne(date.id, now);
      } catch (error) {
        // A lock timeout or deadlock here must not fail the Date screen for both people: the read
        // goes on with the stored row and the once-a-minute sweep closes it, as it does when one
        // of its own dates fails. The id and the error name only, never a name or a place.
        this.logger.warn(
          `Timeout on read failed for date ${date.id}: ${
            error instanceof Error ? error.name : 'unknown error'
          }`,
        );
      }
      // The sweep, the other phone or a time change may have won the lock.
      date = await this.activeDateRow(viewerId);
    }
    if (!date) return null;
    const tz = isTimeZone(zone) ? zone : 'UTC';
    const viewerIsA = date.userAId === viewerId;
    const partnerId = viewerIsA ? date.userBId : date.userAId;

    const [
      windows,
      viewerProfile,
      venue,
      meters,
      messages,
      imHere,
      partnerShowUp,
      callOffRow,
    ] = await Promise.all([
      this.latestWindows([viewerId, partnerId]),
      this.db.getRepository(Profile).findOne({ where: { userId: viewerId } }),
      this.venueOf(date.venueId),
      this.metersBetween(viewerId, partnerId),
      this.db.getRepository(DateChatMessage).find({
        where: { dateId: date.id },
        order: { createdAt: 'ASC' },
      }),
      this.imHere.blockFor(date, viewerId, now),
      this.showUp.recordFor(partnerId),
      this.db
        .getRepository(DateCallOff)
        .findOne({ where: { dateId: date.id } }),
    ]);
    const partner = await this.search.profileFor(
      partnerId,
      windows.get(partnerId) ?? null,
      meters ?? Number.NaN,
      date.scheduledAt,
      now,
      tz,
    );
    if (!partner) return null;
    const own = windows.get(viewerId);
    // Either person confirmed (a stored I'm here) closes new change suggestions (Date 05, R3).
    const anyConfirmed = imHere.state !== 'none' || imHere.partnerHere;
    const { change, changeRequest, suggestedTime } =
      await this.changes.payloadFor(date, viewerId, tz, anyConfirmed);

    const cantMakeIt = sentCantMakeIt(messages, viewerId);
    return toActiveDate({
      dateId: date.id,
      scheduledAt: date.scheduledAt,
      venue,
      partner,
      distanceMeters: meters,
      viewer: {
        motivation: own?.motivation ?? null,
        vibes: [...(own?.vibes ?? [])],
        interests: [...(viewerProfile?.interests ?? [])],
      },
      unread: unreadOf(
        messages.map((m) => ({
          senderId: m.senderId,
          reason: m.reason,
          body: m.body,
          createdAt: m.createdAt,
        })),
        viewerId,
        viewerIsA ? date.aChatReadAt : date.bChatReadAt,
      ),
      chatTutorialSeen:
        (viewerIsA ? date.aChatTutorialAt : date.bChatTutorialAt) !== null,
      imHere,
      partnerShowUp,
      suggestedTime,
      // Read the same history as the card. A separate query could see a different send.
      cantMakeIt,
      // Date 11: the request, read at the same moment as the chat. An answered-Keep request stays
      // (the offer never comes back); an agreed one is an outcome and an expired one a cancel.
      callOff: callOffViewOf(callOffRow, viewerId, date.scheduledAt, now),
      canCallOff: canCallOffNow({
        cantMakeIt,
        requestExists: callOffRow !== null,
        meetAt: date.scheduledAt,
        now,
      }),
      coordinateUnlockedAt: date.coordinateUnlockedAt,
      change,
      changeRequest,
      meetDay: meetDay(date.scheduledAt, now, tz),
      endsEnabled: this.endsEnabled(),
      now,
    });
  }

  /**
   * With no active date: the newest ended date (in the chat, or from Date 06) whose outcome the viewer
   * has still to see -- how the match lands on H or Date 08, and how the ender still sees G after a crash.
   */
  async endedOutcome(viewerId: string): Promise<EndedOutcomeDto | null> {
    // The viewer's own I'm here method rides the same read (Date 08: it picks D over C).
    const { entities, raw } = await this.db
      .getRepository(DateEntity)
      .createQueryBuilder('d')
      .leftJoin(
        DateImHere,
        'ih',
        'ih.date_id = d.id AND ih.user_id = :viewerId',
        { viewerId },
      )
      .addSelect('ih.method', 'ih_method')
      .where('(d.user_a_id = :viewerId OR d.user_b_id = :viewerId)')
      .andWhere('d.status IN (:...statuses)', { statuses: ENDED_STATUSES })
      .orderBy('d.ended_at', 'DESC')
      .getRawAndEntities<{ d_id: string; ih_method: ImHereMethod | null }>();
    const methods = new Map(raw.map((r) => [r.d_id, r.ih_method]));
    // Date 11: a called-off date's request carries both I'm heres at the Agree and the Match again
    // answers; only the viewer's own ever reaches the outcome.
    const calledOffIds = entities
      .filter((d) => d.status === DateStatus.CalledOff)
      .map((d) => d.id);
    const calls = new Map(
      (calledOffIds.length
        ? await this.db
            .getRepository(DateCallOff)
            .find({ where: { dateId: In(calledOffIds) } })
        : []
      ).map((c) => [c.dateId, c]),
    );
    const rows = entities.map((d) =>
      Object.assign(d, {
        viewerImHereMethod: methods.get(d.id) ?? null,
        callOff: calls.get(d.id) ?? null,
      }),
    );
    // A cancel stores `cancelled_at`, not `ended_at`, so the newest is read from whichever is set.
    const at = (d: DateEntity) => (d.endedAt ?? d.cancelledAt)?.getTime() ?? 0;
    rows.sort((x, y) => at(y) - at(x));
    const row = rows.find((d) => endedOutcomeOf(d, viewerId, '') !== null);
    if (!row) return null;
    const partnerId = row.userAId === viewerId ? row.userBId : row.userAId;
    const [profile, photo] = await Promise.all([
      this.db.getRepository(Profile).findOne({ where: { userId: partnerId } }),
      this.search.firstPhotoUrl(partnerId),
    ]);
    const outcome = endedOutcomeOf(
      row,
      viewerId,
      firstName(profile?.displayName ?? null),
    );
    // The match's photo travels with the outcome: at the next launch no date is held to take it from,
    // and H drew an initial (the SHOWUP-194 review).
    if (outcome && photo) outcome.photoUrl = photo;
    return outcome;
  }

  /** `GET /me/date/profile`: the match's full profile, built as the queue builds it. */
  async partnerProfile(
    viewerId: string,
    zone: string | undefined,
    now: Date = new Date(),
  ): Promise<SearchProfileDto | null> {
    const date = await this.activeDateRow(viewerId);
    if (!date) return null;
    const partnerId = date.userAId === viewerId ? date.userBId : date.userAId;
    const [windows, meters] = await Promise.all([
      this.latestWindows([partnerId]),
      this.metersBetween(viewerId, partnerId),
    ]);
    return this.search.profileFor(
      partnerId,
      windows.get(partnerId) ?? null,
      meters ?? Number.NaN,
      date.scheduledAt,
      now,
      zone,
    );
  }

  /**
   * Each person's latest COMMITTED Check-In window -- the one the date was matched from. Not only
   * an open one: a date can outlive the window it came from, and its motivation and vibes still
   * describe what the two people said they wanted.
   */
  private async latestWindows(
    ids: string[],
  ): Promise<Map<string, CheckInWindow>> {
    const rows = await this.db.getRepository(CheckInWindow).find({
      where: { userId: In(ids), committedAt: Not(IsNull()) },
      order: { committedAt: 'ASC' },
    });
    return new Map(rows.map((w) => [w.userId, w]));
  }

  private async venueOf(
    venueId: string | null,
  ): Promise<{ name: string; address: string | null } | null> {
    if (!venueId) return null;
    const rows = await this.db.query<
      Array<{ name: string; address: string | null }>
    >(`SELECT "name", "address" FROM "venues" WHERE "id" = $1`, [venueId]);
    return rows[0] ?? null;
  }

  /**
   * Between the two people's latest located Check-Ins, whatever their hours -- Search's own
   * distance only counts hours still open, and a date outlives those. Null when either has none.
   */
  private async metersBetween(a: string, b: string): Promise<number | null> {
    const rows = await this.db.query<Array<{ meters: number | null }>>(
      `SELECT ST_Distance(x."location", y."location") AS "meters"
         FROM (SELECT "location" FROM "check_ins" WHERE "user_id" = $1 AND "location" IS NOT NULL
                ORDER BY "availability_start" DESC LIMIT 1) x,
              (SELECT "location" FROM "check_ins" WHERE "user_id" = $2 AND "location" IS NOT NULL
                ORDER BY "availability_start" DESC LIMIT 1) y`,
      [a, b],
    );
    const m = rows[0]?.meters;
    return m == null ? null : Number(m);
  }
}

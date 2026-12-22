import {
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectDataSource, InjectRepository } from '@nestjs/typeorm';
import { DataSource, EntityManager, Repository } from 'typeorm';

import { IceBreaker } from '../ice-breakers/ice-breaker.entity';
import { refusalException } from './date-end.service';
import {
  CreateImHereDto,
  ImHereCodeDto,
  ImHereDto,
  ImHereScanDto,
} from './dto/im-here.dto';
import { DateImHere } from './entities/date-im-here.entity';
import { DateEntity } from './entities/date.entity';
import { ImHereAnnouncer } from './im-here-announcer';
import {
  dateEndsAt,
  gpsRefusal,
  imHereActive,
  type ImHereEntry,
  ImHereMethod,
  type ImHereRow,
  type ImHereRefusal,
  scanOpen,
  tapInWindow,
  toImHere,
} from './util/im-here';
import {
  imHereCodeSecret,
  issueImHereCode,
  readImHereCode,
} from './util/im-here-code';

/** The `message` of each refusal. Internal wording: the app maps the `code` to its own sheet. */
export const IM_HERE_REFUSAL_TEXT: Record<ImHereRefusal, string> = {
  outside_window:
    "I'm here is open from 10 minutes before the meet time to 30 minutes after it",
  too_far: 'Not at the meeting point',
  not_active: 'This date is no longer active',
  bad_code: 'That code is not valid for this date',
  not_yet_here: "Tap I'm here first",
  inaccurate: 'The location fix is not accurate enough',
};

/** A 409 with the refusal `code` in its body, in `refusalException`'s shape. */
export function imHereRefusal(code: ImHereRefusal) {
  return refusalException(code, IM_HERE_REFUSAL_TEXT[code]);
}

/** One I'm here this call stored (for the events and pushes that read it): whose, and how. */
export interface ImHereFact {
  userId: string;
  method: ImHereMethod;
}

/**
 * What an I'm here call did: the caller's block (the response), the rows it stored (none for a
 * repeat), and whether it turned `met` true. Internal: only `imHere` is ever answered.
 */
export interface ImHereOutcome {
  imHere: ImHereDto;
  stored: ImHereFact[];
  metSet: boolean;
}

/** A write's outcome inside the service, with the locked date row the announcement reads. */
interface Written extends ImHereOutcome {
  date: DateEntity;
}

interface NewFact extends ImHereFact {
  codeId?: string;
  confirmedById?: string;
}

/**
 * I'm here (Date 03, SHOWUP-211; spec R6–R10): the GPS tap, the code, the scan and "{name} is here".
 *
 * EVERY WRITE IS SERIALISED PER DATE. Each runs in one transaction under a row lock on the date
 * (`SELECT ... FOR UPDATE`, as `DateEndService.end` takes), so two taps, two phones, a scan racing a
 * confirm, or a write racing an end resolve one after the other, and the loser reads the winner's
 * rows. The checks live here, never on the phone: the date is active, the window (with the 60 s
 * client-clock rule), and 50 m from the meeting point by PostGIS. Nothing is stored on a refusal.
 *
 * A FACT STANDS. One row per person per date; a second tap answers the stored state. A scan or a
 * confirm never rewrites a stored row: it only turns `met` true on both.
 *
 * NOTHING LEAKS. Coordinates, accuracy and distances are read and written in SQL here and nowhere
 * else: never in a response, a log, an event or an error. Every answer is the caller's `imHere`.
 *
 * AFTER THE COMMIT, the write's outcome is announced (`ImHereAnnouncer`): one `arrival_confirmed` per
 * person stored and the `date_partner_here` push to the other person. Awaited, so the other phone's
 * re-read on that push already sees the fact; a failure there never fails the write.
 */
@Injectable()
export class ImHereService {
  private readonly logger = new Logger(ImHereService.name);

  constructor(
    @InjectDataSource() private readonly db: DataSource,
    @InjectRepository(DateEntity)
    private readonly dates: Repository<DateEntity>,
    @InjectRepository(DateImHere)
    private readonly rows: Repository<DateImHere>,
    @InjectRepository(IceBreaker)
    private readonly iceBreakers: Repository<IceBreaker>,
    private readonly config: ConfigService,
    private readonly announcer: ImHereAnnouncer,
  ) {}

  /**
   * The I'm here tap (`POST /dates/:id/im-here`). Stored → the caller's block. Already stored → the
   * same, nothing written (idempotent). 409 `not_active`, `outside_window`, `too_far` or `inaccurate` (accuracy worse than 100 m) otherwise.
   */
  async tap(
    dateId: string,
    userId: string,
    dto: CreateImHereDto,
    now: Date = new Date(),
  ): Promise<ImHereOutcome> {
    await this.participantDate(dateId, userId);
    const done = await this.db.transaction(async (em) => {
      const date = await this.lockActive(em, dateId, now);
      if (await this.hasRow(em, dateId, userId)) {
        return this.outcome(em, date, userId, [], false, now);
      }
      if (!tapInWindow(date.scheduledAt, new Date(dto.clientTime), now)) {
        throw imHereRefusal('outside_window');
      }
      const metres = await this.metresToMeetingPoint(em, date.venueId, dto);
      const refused = gpsRefusal(dto.accuracyM, metres);
      if (refused) throw imHereRefusal(refused);

      const inserted = await em.query<unknown>(
        `INSERT INTO "date_im_here"
           ("date_id", "user_id", "method", "met", "location", "accuracy_m", "created_at")
         VALUES ($1, $2, 'gps', false,
                 ST_SetSRID(ST_MakePoint($3, $4), 4326)::geography, $5, $6)
         ON CONFLICT ("date_id", "user_id") DO NOTHING
         RETURNING "user_id"`,
        [
          dateId,
          userId,
          dto.longitude,
          dto.latitude,
          dto.accuracyM ?? null,
          now,
        ],
      );
      const stored = normalise<{ user_id: string }>(inserted).map((r) => ({
        userId: r.user_id,
        method: ImHereMethod.Gps,
      }));
      return this.outcome(em, date, userId, stored, false, now);
    });
    return this.announced(done, userId, dto.entry, now);
  }

  /**
   * The caller's own code (`GET /dates/:id/im-here/code`), valid until the date's end (meet + 2 h)
   * and only for the other person of this date. Issued from meet − 10 on, and after + 30 until the
   * end, as the scan: 409 `outside_window` before the window opens, `not_active` once it is over.
   */
  async code(
    dateId: string,
    userId: string,
    now: Date = new Date(),
  ): Promise<ImHereCodeDto> {
    const date = await this.participantDate(dateId, userId);
    if (!imHereActive(date.status, date.scheduledAt, now)) {
      throw imHereRefusal('not_active');
    }
    if (!scanOpen(date.scheduledAt, now)) {
      throw imHereRefusal('outside_window');
    }
    // Whole seconds, as the token holds it, so the answer and the code agree to the second.
    const expiresAt = new Date(
      Math.floor(dateEndsAt(date.scheduledAt).getTime() / 1000) * 1000,
    );
    return {
      code: issueImHereCode(
        { dateId: date.id, userId, expiresAt },
        this.secret(),
      ),
      expiresAt: expiresAt.toISOString(),
    };
  }

  /**
   * A scan of the other person's code (`POST /dates/:id/im-here/scan`): both are confirmed and met
   * for a fact. The scanner is stored `scan` even after the window; each person already stored keeps
   * their row and only gains `met`. 409 `not_active`, `outside_window` (before meet − 10) or
   * `bad_code` (malformed, forged, expired, the caller's own, another date's or another person's).
   */
  async scan(
    dateId: string,
    userId: string,
    dto: ImHereScanDto,
    now: Date = new Date(),
  ): Promise<ImHereOutcome> {
    await this.participantDate(dateId, userId);
    const done = await this.db.transaction(async (em) => {
      const date = await this.lockActive(em, dateId, now);
      if (!scanOpen(date.scheduledAt, now)) {
        throw imHereRefusal('outside_window');
      }
      const partnerId = partnerOf(date, userId);
      const read = readImHereCode(dto.code.trim(), this.secret(), now);
      if (
        !read.ok ||
        read.claims.dateId !== date.id.toLowerCase() ||
        read.claims.userId !== partnerId.toLowerCase()
      ) {
        throw imHereRefusal('bad_code');
      }
      const stored = await this.storeFacts(em, dateId, now, [
        { userId, method: ImHereMethod.Scan, codeId: read.codeId },
        { userId: partnerId, method: ImHereMethod.Scan, codeId: read.codeId },
      ]);
      const metSet = await this.setMet(em, dateId);
      return this.outcome(em, date, userId, stored, metSet, now);
    });
    return this.announced(done, userId, null, now);
  }

  /**
   * "{name} is here" (`POST /dates/:id/im-here/partner`): the caller confirms the other person, and
   * the two met for a fact. Needs the caller's own I'm here first (409 `not_yet_here`); a stored
   * row of the other person is kept and only gains `met`. No undo.
   */
  async confirmPartner(
    dateId: string,
    userId: string,
    now: Date = new Date(),
  ): Promise<ImHereOutcome> {
    await this.participantDate(dateId, userId);
    const done = await this.db.transaction(async (em) => {
      const date = await this.lockActive(em, dateId, now);
      if (!(await this.hasRow(em, dateId, userId))) {
        throw imHereRefusal('not_yet_here');
      }
      const stored = await this.storeFacts(em, dateId, now, [
        {
          userId: partnerOf(date, userId),
          method: ImHereMethod.Partner,
          confirmedById: userId,
        },
      ]);
      const metSet = await this.setMet(em, dateId);
      return this.outcome(em, date, userId, stored, metSet, now);
    });
    return this.announced(done, userId, null, now);
  }

  /** The viewer's `imHere` block for the Date screen's payload (`GET /me/date`). */
  async blockFor(
    date: DateEntity,
    viewerId: string,
    now: Date = new Date(),
  ): Promise<ImHereDto> {
    const rows = await this.rows.find({
      where: { dateId: date.id },
      select: { userId: true, met: true, createdAt: true },
    });
    const both = rows.length >= 2;
    const ids = both
      ? (
          await this.iceBreakers.find({
            where: { active: true },
            select: { id: true },
          })
        ).map((r) => r.id)
      : [];
    return build(date, viewerId, rows, ids, now);
  }

  /** Inserts each fact whose person has no row yet; a stored row is never touched. */
  private async storeFacts(
    em: EntityManager,
    dateId: string,
    now: Date,
    facts: NewFact[],
  ): Promise<ImHereFact[]> {
    const stored: ImHereFact[] = [];
    for (const f of facts) {
      const inserted = await em.query<unknown>(
        `INSERT INTO "date_im_here"
           ("date_id", "user_id", "method", "met", "code_id", "confirmed_by_id", "created_at")
         VALUES ($1, $2, $3, true, $4, $5, $6)
         ON CONFLICT ("date_id", "user_id") DO NOTHING
         RETURNING "user_id"`,
        [
          dateId,
          f.userId,
          f.method,
          f.codeId ?? null,
          f.confirmedById ?? null,
          now,
        ],
      );
      if (normalise(inserted).length > 0) {
        stored.push({ userId: f.userId, method: f.method });
      }
    }
    return stored;
  }

  /** `met` turns true on both rows (and never back). True when this call changed a row. */
  private async setMet(em: EntityManager, dateId: string): Promise<boolean> {
    const changed = await em.query<unknown>(
      `UPDATE "date_im_here" SET "met" = true
        WHERE "date_id" = $1 AND "met" = false
    RETURNING "user_id"`,
      [dateId],
    );
    return normalise(changed).length > 0;
  }

  /**
   * PostGIS `ST_Distance` (WGS84 spheroid, as `LocationService.distanceToVenueMeters`) from the
   * reported point to the meeting point, the date's venue row. Read in the locked transaction, so
   * the meeting point measured is the one the date holds. Null with no venue to measure from.
   * The number goes to `gpsRefusal` and nowhere else.
   */
  private async metresToMeetingPoint(
    em: EntityManager,
    venueId: string | null,
    point: { latitude: number; longitude: number },
  ): Promise<number | null> {
    if (!venueId) return null;
    const rows = await em.query<Array<{ metres: number | string | null }>>(
      `SELECT ST_Distance(
         v."location",
         ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography
       ) AS "metres"
       FROM "venues" v WHERE v."id" = $3`,
      [point.longitude, point.latitude, venueId],
    );
    const metres = rows[0]?.metres;
    return metres == null ? null : Number(metres);
  }

  /**
   * Announces a committed write (the event and the push) and answers its outcome. Runs after the
   * transaction: the fact is stored whatever happens here, so a failure is logged by name only.
   */
  private async announced(
    done: Written,
    callerId: string,
    entry: ImHereEntry | null,
    now: Date,
  ): Promise<ImHereOutcome> {
    const { date, ...outcome } = done;
    try {
      await this.announcer.announce({
        date,
        callerId,
        stored: outcome.stored,
        imHere: outcome.imHere,
        entry,
        now,
      });
    } catch (error) {
      this.logger.warn(
        `I'm here announce failed for date ${date.id}: ${
          error instanceof Error ? error.name : 'unknown error'
        }`,
      );
    }
    return outcome;
  }

  private async outcome(
    em: EntityManager,
    date: DateEntity,
    viewerId: string,
    stored: ImHereFact[],
    metSet: boolean,
    now: Date,
  ): Promise<Written> {
    const rows = await em.find(DateImHere, {
      where: { dateId: date.id },
      select: { userId: true, met: true, createdAt: true },
    });
    const ids =
      rows.length >= 2
        ? (
            await em.find(IceBreaker, {
              where: { active: true },
              select: { id: true },
            })
          ).map((r) => r.id)
        : [];
    return {
      imHere: build(date, viewerId, rows, ids, now),
      stored,
      metSet,
      date,
    };
  }

  private hasRow(
    em: EntityManager,
    dateId: string,
    userId: string,
  ): Promise<boolean> {
    return em.exists(DateImHere, { where: { dateId, userId } });
  }

  /** The date under FOR UPDATE; 409 `not_active` unless still confirmed and before meet + 2 h. */
  private async lockActive(
    em: EntityManager,
    dateId: string,
    now: Date,
  ): Promise<DateEntity> {
    const locked = await em.findOne(DateEntity, {
      where: { id: dateId },
      lock: { mode: 'pessimistic_write' },
    });
    if (!locked || !imHereActive(locked.status, locked.scheduledAt, now)) {
      throw imHereRefusal('not_active');
    }
    return locked;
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

  private secret(): string {
    return imHereCodeSecret({
      secret: this.config.get<string>('IM_HERE_CODE_SECRET'),
      nodeEnv: this.config.get<string>('app.env'),
    });
  }
}

function partnerOf(date: DateEntity, userId: string): string {
  return date.userAId === userId ? date.userBId : date.userAId;
}

function build(
  date: DateEntity,
  viewerId: string,
  rows: ImHereRow[],
  iceBreakerIds: string[],
  now: Date,
): ImHereDto {
  return toImHere({
    dateId: date.id,
    meetAt: date.scheduledAt,
    viewerId,
    userAId: date.userAId,
    userBId: date.userBId,
    rows,
    iceBreakerIds,
    now,
  });
}

/** The pg driver answers INSERT / UPDATE ... RETURNING as `[rows, count]` or as rows; unwrap it. */
function normalise<T = unknown>(result: unknown): T[] {
  if (Array.isArray(result) && Array.isArray(result[0])) {
    return result[0] as T[];
  }
  return (result ?? []) as T[];
}

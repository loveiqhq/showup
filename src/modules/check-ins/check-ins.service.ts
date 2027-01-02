import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectDataSource, InjectRepository } from '@nestjs/typeorm';
import {
  DataSource,
  EntityManager,
  LessThanOrEqual,
  MoreThan,
  Repository,
} from 'typeorm';

import { AnalyticsService } from '../analytics/analytics.service';
import { checkInCreatedEvent } from '../analytics/events/server-events';
import { LatLng } from '../location/location.geo';
import { CreateCheckInDto } from './dto/create-check-in.dto';
import { CheckIn } from './entities/check-in.entity';
import {
  availabilityWindowError,
  CheckInStatus,
  DEFAULT_PREPARATION_MINUTES,
  isActiveCheckIn,
  locationError,
  overlapsAnyWindow,
  preparationTimeError,
} from './util/check-in';

/** A nearby, available user surfaced by proximity search — derived data only, never coordinates. */
export interface NearbyCheckIn {
  userId: string;
  /** Distance from the search centre, rounded to the nearest 100 m (never exact coordinates). */
  distanceMeters: number;
  availabilityStart: Date;
  availabilityEnd: Date;
}

@Injectable()
export class CheckInsService {
  constructor(
    @InjectRepository(CheckIn)
    private readonly checkIns: Repository<CheckIn>,
    @InjectDataSource()
    private readonly dataSource: DataSource,
    private readonly analytics: AnalyticsService,
  ) {}

  /**
   * Create a check-in for the user, after validating the availability window and confirming the
   * user has no live/upcoming check-in already (one at a time).
   */
  async create(userId: string, dto: CreateCheckInDto): Promise<CheckIn> {
    const start = new Date(dto.availabilityStart);
    const end = new Date(dto.availabilityEnd);
    const now = new Date();

    const error = availabilityWindowError(start, end, now);
    if (error) throw new BadRequestException(error);

    const preparationMinutes =
      dto.preparationMinutes ?? DEFAULT_PREPARATION_MINUTES;
    const prepError = preparationTimeError(preparationMinutes);
    if (prepError) throw new BadRequestException(prepError);

    const { latitude, longitude } = dto;
    const locError = locationError(latitude, longitude);
    if (locError) throw new BadRequestException(locError);

    // Multiple availability windows per day are allowed (no limit), but they must never overlap in
    // time. Fetch the user's still-live windows (available and not yet ended) and reject only when
    // the new one genuinely overlaps one of them; back-to-back windows are fine.
    const liveWindows = await this.checkIns.find({
      where: {
        userId,
        status: CheckInStatus.Available,
        availabilityEnd: MoreThan(now),
      },
    });
    if (overlapsAnyWindow(start, end, liveWindows)) {
      throw new BadRequestException(
        'That availability window overlaps one you already have',
      );
    }

    const checkIn = await this.checkIns.save(
      this.checkIns.create({
        userId,
        status: CheckInStatus.Available,
        availabilityStart: start,
        availabilityEnd: end,
        preparationMinutes,
      }),
    );

    // Store the location via PostGIS (kept out of the ORM entity on purpose — see the migration).
    if (latitude != null && longitude != null) {
      await this.dataSource.query(
        `UPDATE check_ins SET location = ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography WHERE id = $3`,
        [longitude, latitude, checkIn.id],
      );
    }

    void this.analytics.trackServerEvent({
      userId,
      ...checkInCreatedEvent({ hasLocation: latitude != null }),
    });

    return checkIn;
  }

  /** The user's currently-active check-in (available and inside its window), or null. */
  async findActive(userId: string): Promise<CheckIn | null> {
    const now = new Date();
    const candidates = await this.checkIns.find({
      where: { userId, status: CheckInStatus.Available },
      order: { availabilityEnd: 'DESC' },
    });
    return candidates.find((c) => isActiveCheckIn(c, now)) ?? null;
  }

  /**
   * SHOWUP-42 — users who are available RIGHT NOW within `radiusMeters` of a search centre.
   *
   * Filters: status available, a location is set, the availability window is currently open, the
   * account is not suspended/deleted/leaving, the moderation standing is not limited/banned (Epic
   * 12, SHOWUP-79), and the user is not in the exclusion list (the viewer themselves plus any
   * blocked users). Ordered nearest-first. Returns derived distance only — never coordinates.
   *
   * The block list is passed in by the caller (matching supplies it from SafetyService, Epic 12).
   */
  async findNearbyAvailable(params: {
    center: LatLng;
    radiusMeters: number;
    now?: Date;
    /** The viewer's own id, so they don't match themselves. */
    excludeUserId?: string;
    /** Users the viewer has blocked / been blocked by (Epic 12 will supply this). */
    blockedUserIds?: string[];
  }): Promise<NearbyCheckIn[]> {
    const now = params.now ?? new Date();
    const excluded = [
      ...(params.excludeUserId ? [params.excludeUserId] : []),
      ...(params.blockedUserIds ?? []),
    ];

    const center = `ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography`;
    const rows = await this.dataSource.query<
      Array<{
        userId: string;
        distanceMeters: string | number;
        availabilityStart: string;
        availabilityEnd: string;
      }>
    >(
      `SELECT c.user_id AS "userId",
              round(ST_Distance(c.location, ${center})::numeric, -2)::float8 AS "distanceMeters",
              c.availability_start AS "availabilityStart",
              c.availability_end   AS "availabilityEnd"
         FROM check_ins c
         JOIN users u ON u.id = c.user_id
        WHERE c.status = 'available'
          AND c.location IS NOT NULL
          AND c.availability_start <= $3
          AND c.availability_end   >  $3
          AND u.status NOT IN ('suspended', 'deleted', 'deletion_pending')
          AND u.moderation_standing NOT IN ('limited', 'banned')
          AND c.user_id <> ALL($4::uuid[])
          AND ST_DWithin(c.location, ${center}, $5)
        ORDER BY ST_Distance(c.location, ${center}) ASC`,
      [
        params.center.lng,
        params.center.lat,
        now,
        excluded,
        params.radiusMeters,
      ],
    );

    return rows.map((r) => ({
      userId: r.userId,
      distanceMeters: Number(r.distanceMeters),
      availabilityStart: new Date(r.availabilityStart),
      availabilityEnd: new Date(r.availabilityEnd),
    }));
  }

  /**
   * Where a person said they would be at `at`: the place the hours holding that moment were committed
   * with, or null. For server-side venue selection only; coordinates are never returned to a client.
   */
  async locationAt(
    userId: string,
    at: Date,
    db: Pick<EntityManager, 'query'> = this.dataSource,
  ): Promise<LatLng | null> {
    const rows = await db.query<
      Array<{ lat: string | number; lng: string | number }>
    >(
      `SELECT ST_Y(location::geometry) AS lat, ST_X(location::geometry) AS lng
         FROM check_ins
        WHERE user_id = $1
          AND status = 'available'
          AND location IS NOT NULL
          AND availability_start <= $2
          AND availability_end   >  $2
        ORDER BY availability_end DESC
        LIMIT 1`,
      [userId, at],
    );
    if (rows.length === 0) return null;
    return { lat: Number(rows[0].lat), lng: Number(rows[0].lng) };
  }

  /** Cancel a check-in. Only the owner may cancel their own. */
  async cancel(userId: string, id: string): Promise<CheckIn> {
    const checkIn = await this.checkIns.findOne({ where: { id } });
    if (!checkIn) throw new NotFoundException('Check-In not found');
    if (checkIn.userId !== userId) {
      throw new ForbiddenException('You can only cancel your own Check-In');
    }
    checkIn.status = CheckInStatus.Cancelled;
    return this.checkIns.save(checkIn);
  }

  /**
   * Mark past-window available check-ins as expired. This is the body the background job (SHOWUP-40)
   * will run once Redis/BullMQ (Epic 17) is wired. It is housekeeping only: matching and `findActive`
   * already treat past-window check-ins as inactive via `isActiveCheckIn`, so correctness does not
   * depend on this running, and running it twice is harmless (idempotent). Returns the count expired.
   */
  async expireDue(now: Date = new Date()): Promise<number> {
    const result = await this.checkIns.update(
      {
        status: CheckInStatus.Available,
        availabilityEnd: LessThanOrEqual(now),
      },
      { status: CheckInStatus.Expired },
    );
    return result.affected ?? 0;
  }

  /**
   * SHOWUP-70 — available check-ins whose window ends within `withinMinutes` and that have not yet
   * been reminded. Cancelled/expired check-ins are excluded (status filter), and already-reminded
   * ones are excluded (`expiry_reminder_sent_at IS NULL`), so the reminder scan is safe to re-run.
   */
  findExpiringSoon(
    withinMinutes: number,
    now: Date = new Date(),
  ): Promise<CheckIn[]> {
    const until = new Date(now.getTime() + withinMinutes * 60_000);
    return this.checkIns
      .createQueryBuilder('c')
      .where('c.status = :status', { status: CheckInStatus.Available })
      .andWhere('c.availabilityEnd > :now', { now })
      .andWhere('c.availabilityEnd <= :until', { until })
      .andWhere('c.expiryReminderSentAt IS NULL')
      .getMany();
  }

  /** Record that the expiry reminder was sent for a check-in, so it is not sent again (SHOWUP-70). */
  async markExpiryReminderSent(
    id: string,
    now: Date = new Date(),
  ): Promise<void> {
    await this.checkIns.update({ id }, { expiryReminderSentAt: now });
  }
}

import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectDataSource, InjectRepository } from '@nestjs/typeorm';
import { DataSource, In, Repository } from 'typeorm';

import { AnalyticsService } from '../analytics/analytics.service';
import {
  likeSentEvent,
  likeExpiredEvent,
  likeWithdrawnEvent,
  matchCreatedEvent,
} from '../analytics/events/server-events';
import { dateConfirmedEvent } from '../analytics/events/date-events';
import { CheckInsService } from '../check-ins/check-ins.service';
import { DateEntity } from '../dates/entities/date.entity';
import { DatesService } from '../dates/dates.service';
import { LatLng } from '../location/location.geo';
import { Profile } from '../profiles/entities/profile.entity';
import { SafetyService } from '../safety/safety.service';
import { Availability, SearchService } from '../search/search.service';
import { RankerConfigService } from '../search/ranker/ranker-config.service';
import { meetTime } from '../search/util/search';
import { isDiscoverable } from '../safety/util/safety';
import { User } from '../users/entities/user.entity';
import { CreateLikeDto, likeMessage } from './dto/create-like.dto';
import { Like } from './entities/like.entity';
import { Match } from './entities/match.entity';
import {
  INELIGIBLE_USER_STATUSES,
  LikeCloseReason,
  LikeStatus,
  MatchStatus,
  orderedUserPair,
} from './util/match';

const DEFAULT_DISCOVERY_RADIUS_METERS = 50_000;

@Injectable()
export class MatchingService {
  constructor(
    @InjectRepository(Like) private readonly likes: Repository<Like>,
    @InjectRepository(Match) private readonly matches: Repository<Match>,
    @InjectRepository(Profile) private readonly profiles: Repository<Profile>,
    @InjectRepository(User) private readonly users: Repository<User>,
    @InjectDataSource() private readonly dataSource: DataSource,
    private readonly checkIns: CheckInsService,
    private readonly safety: SafetyService,
    private readonly dates: DatesService,
    private readonly analytics: AnalyticsService,
    private readonly search: SearchService,
    private readonly rankerConfig: RankerConfigService,
  ) {}

  /**
   * Send a like (Search 01). Idempotent per viewer and profile: a retry of a like already saved
   * answers with that like and fires nothing again, so a background retry can never make a second
   * one.
   *
   * A match needs mutual interest AND a date that still fits both Check-Ins (`meetTime`), read at the
   * moment the like reached the server: `now`. A like that no longer fits closes `no_overlap` here,
   * whether or not the expiry job has run.
   *
   * A like that closed without a decision opens again when it is sent again: a new Check-In is a
   * new chance, and the Search queue shows that person again once their like is closed.
   *
   * A LIKE TO SOMEONE NO LONGER AVAILABLE IS ACCEPTED AND CLOSED AT ONCE (Search 02), with the
   * reason in `closed`: they matched someone else, or no date fits any more. For a plain like
   * that is all -- it simply never becomes mutual, and the app shows success. For a CONFIRM (the
   * person had liked the sender) it is the refusal: the app shows the sorry sheet for that reason.
   * Confirms are serialised per person in `createMatch`, so of two confirms arriving together the
   * first wins and the other answers `closed: matched`.
   */
  async sendLike(
    senderId: string,
    dto: CreateLikeDto,
    now: Date = new Date(),
  ): Promise<{ like: Like; match?: Match }> {
    const targetId = dto.targetUserId;
    if (targetId === senderId) {
      throw new BadRequestException('You cannot like yourself');
    }

    // Locked out of matching until they review their current date — no looking for others meanwhile.
    if (await this.dates.isLockedFromMatching(senderId)) {
      // Unless this is the like that made that date, sent again because its answer was lost.
      const won = await this.matchedLike(senderId, targetId);
      if (won) return won;
      throw new BadRequestException(
        'Finish reviewing your current date before matching again',
      );
    }

    const target = await this.users.findOne({ where: { id: targetId } });
    if (!target) throw new NotFoundException('User not found');
    if (
      INELIGIBLE_USER_STATUSES.includes(target.status) ||
      !isDiscoverable(target.moderationStanding)
    ) {
      throw new BadRequestException('You cannot like this user');
    }
    // Safety (Epic 12, SHOWUP-77): a block in either direction prevents a like.
    if (await this.safety.isBlockedEitherWay(senderId, targetId)) {
      throw new BadRequestException('You cannot like this user');
    }

    // ANY sender may attach a message; only a Premium RECIPIENT may read it (Search 01, 03).
    const message = likeMessage(dto.message);
    const { like, created } = await this.saveLike(senderId, targetId, message);

    if (created) {
      const attended =
        (await this.search.attendedCounts([targetId])).get(targetId) ?? 0;
      void this.analytics.trackServerEvent({
        userId: senderId,
        ...likeSentEvent({
          hasMessage: message != null,
          targetAttendedCount: attended,
          position: dto.position,
          feedRequestId: dto.feedRequestId,
        }),
      });
    }
    if (like.status !== LikeStatus.Active) return { like };

    // A match needs a date that still fits, and the other person still free...
    const availability = await this.search.availabilityOf(
      senderId,
      targetId,
      now,
    );
    if (availability.status !== Availability.Available) {
      return {
        like: await this.closeAtOnce(like, targetId, availability.status, now),
      };
    }

    // ...and the interest to be mutual.
    const reciprocal = await this.likes.findOne({
      where: {
        senderId: targetId,
        receiverId: senderId,
        status: LikeStatus.Active,
      },
    });
    if (!reciprocal) return { like };

    const made = await this.createMatch(
      senderId,
      targetId,
      [like.id, reciprocal.id],
      now,
    );
    // Lost the race: one of the two took another match first, which closed these likes -- or the
    // hours ran out in between. Either way this confirm is refused, with the reason.
    if (!made) {
      // Or the two confirmed each other at once, and theirs made this very match.
      const won = await this.matchedLike(senderId, targetId);
      if (won) return won;
      const reread =
        (await this.likes.findOne({ where: { id: like.id } })) ?? like;
      if (reread.status === LikeStatus.Withdrawn) {
        await this.search.closeReceivedFrom(
          senderId,
          [{ senderId: targetId, status: Availability.Matched }],
          now,
          now,
        );
        return { like: reread };
      }
      const after = await this.search.availabilityOf(senderId, targetId, now);
      return {
        like: await this.closeAtOnce(
          reread,
          targetId,
          after.status === Availability.NoOverlap
            ? Availability.NoOverlap
            : Availability.Matched,
          now,
        ),
      };
    }
    const { match, withdrawn, date } = made;
    void this.analytics.trackServerEvent({
      userId: senderId,
      ...matchCreatedEvent({ matchId: match.id }),
    });
    const pair = new Set([senderId, targetId]);
    for (const w of withdrawn) {
      void this.analytics.trackServerEvent({
        userId: w.senderId,
        ...likeWithdrawnEvent({ matchId: match.id, reason: 'matched' }),
      });
      // A like TO one of the two just matched closed unanswered: `like_expired`, target_matched.
      // One the two had sent is their own withdrawal, not an unanswered like.
      if (pair.has(w.receiverId) && !pair.has(w.senderId)) {
        void this.analytics.trackServerEvent({
          userId: w.senderId,
          ...likeExpiredEvent({
            hoursOpen:
              (now.getTime() - new Date(w.openedAt).getTime()) / 3_600_000,
            reason: 'target_matched',
          }),
        });
      }
    }
    like.status = LikeStatus.Matched;
    like.matchId = match.id;

    if (date.created) {
      // Counted once per date, keyed to the canonical first participant.
      void this.analytics.trackServerEvent({
        userId: date.date.userAId,
        ...dateConfirmedEvent(date.date),
      });
    }

    return { like, match };
  }

  /**
   * Closes a like that has just landed on someone no longer available, with the reason, and fires
   * `like_withdrawn` for it. The like that person had sent the sender, if any, closes for the same
   * reason -- and the sender is shown it closed now (the sorry sheet, the card closed in place), so
   * it counts as seen on the Likes tab.
   */
  private async closeAtOnce(
    like: Like,
    targetId: string,
    status: Availability.Matched | Availability.NoOverlap,
    now: Date,
  ): Promise<Like> {
    const reason =
      status === Availability.Matched
        ? LikeCloseReason.Matched
        : LikeCloseReason.NoOverlap;
    const matchId =
      reason === LikeCloseReason.Matched
        ? await this.activeMatchIdOf(targetId)
        : null;
    await this.search.closeLikes([like.id], reason, matchId, now);
    await this.search.closeReceivedFrom(
      like.senderId,
      [{ senderId: targetId, status }],
      now,
      now,
    );
    return (await this.likes.findOne({ where: { id: like.id } })) ?? like;
  }

  /** This person's like that made a match still on, with that match -- or null. */
  private async matchedLike(
    senderId: string,
    receiverId: string,
  ): Promise<{ like: Like; match: Match } | null> {
    const like = await this.likes.findOne({
      where: { senderId, receiverId, status: LikeStatus.Matched },
    });
    if (!like?.matchId) return null;
    const match = await this.matches.findOne({
      where: { id: like.matchId, status: MatchStatus.Active },
    });
    return match && { like, match };
  }

  /** The match that took this person, when they have one: what closed a like to them. */
  private async activeMatchIdOf(userId: string): Promise<string | null> {
    const match = await this.matches.findOne({
      where: [
        { userAId: userId, status: MatchStatus.Active },
        { userBId: userId, status: MatchStatus.Active },
      ],
      order: { updatedAt: 'DESC' },
    });
    return match?.id ?? null;
  }

  /**
   * The like row, created or reopened. `created` is true when a like was SENT by this call -- a new
   * row or a closed one opened again -- and false for a retry of one already open or matched.
   */
  private async saveLike(
    senderId: string,
    receiverId: string,
    message: string | null,
  ): Promise<{ like: Like; created: boolean }> {
    const existing = await this.likes.findOne({
      where: { senderId, receiverId },
    });
    // Date 11: a call-off both answered Match again Yes puts the two back in each other's Search, so
    // the like that made the called-off match opens again too.
    const again =
      existing?.status === LikeStatus.Matched &&
      !(await this.matchedLike(senderId, receiverId)) &&
      (await this.search.calledOffMutualYes(senderId, [receiverId])).has(
        receiverId,
      );
    if (existing && (existing.status === LikeStatus.Withdrawn || again)) {
      existing.status = LikeStatus.Active;
      existing.closedReason = null;
      existing.closedAt = null;
      existing.matchId = null;
      existing.message = message;
      existing.openedAt = new Date();
      return { like: await this.likes.save(existing), created: true };
    }
    if (existing) return { like: existing, created: false };
    // Two retries can race past the lookup; the unique constraint decides, and the loser reads
    // the winner's row instead of answering 500.
    const inserted = await this.dataSource.query<Array<{ id: string }>>(
      `INSERT INTO "likes" ("sender_id", "receiver_id", "status", "message")
       VALUES ($1, $2, $3, $4)
       ON CONFLICT ON CONSTRAINT "uq_likes_sender_receiver" DO NOTHING
       RETURNING "id"`,
      [senderId, receiverId, LikeStatus.Active, message],
    );
    const like = await this.likes.findOneOrFail({
      where: { senderId, receiverId },
    });
    return { like, created: inserted.length > 0 };
  }

  /**
   * Creates the match and closes every other open like involving either person, in one
   * transaction -- 1 match = 1 date.
   *
   * SERIALISED PER PERSON. Both users' rows are locked, always in id order so two transactions can
   * never deadlock, and the two likes are re-read under the lock: if either has closed meanwhile
   * (one of the pair took another match first), nothing is created and null is returned. Without
   * the lock, two mutual likes arriving together for one person made two matches.
   *
   * The date is made here too, at the `meetTime` of this same confirm; null is also returned when no
   * date fits any more.
   *
   * WHICH LIKES CLOSE: every open like with either person at either end ("either person's other
   * like became mutual first", `like_withdrawn`). Their recipients see them as Too late.
   */
  private async createMatch(
    u1: string,
    u2: string,
    likeIds: string[],
    now: Date,
  ): Promise<{
    match: Match;
    date: { date: DateEntity; created: boolean };
    withdrawn: Array<{ senderId: string; receiverId: string; openedAt: Date }>;
  } | null> {
    const [userAId, userBId] = orderedUserPair(u1, u2);
    const config = await this.rankerConfig.current();
    return this.dataSource.transaction(async (manager) => {
      await manager.query(
        `SELECT "id" FROM "users" WHERE "id" = ANY($1::uuid[]) ORDER BY "id" FOR UPDATE`,
        [[userAId, userBId]],
      );
      const open = await manager.count(Like, {
        where: { id: In(likeIds), status: LikeStatus.Active },
      });
      if (open !== likeIds.length) return null;

      const spans = await this.search.liveSpansOf([u1, u2], now, manager);
      const meetAt = meetTime(
        spans.get(u1) ?? [],
        spans.get(u2) ?? [],
        now,
        config,
      );
      if (!meetAt) return null;

      // One row per pair for life (`uq_matches_pair`): the same two people matching again in a
      // later Check-In reactivate it.
      let match = await manager.findOne(Match, {
        where: { userAId, userBId },
      });
      if (!match) {
        match = manager.create(Match, {
          userAId,
          userBId,
          status: MatchStatus.Active,
        });
      } else {
        match.status = MatchStatus.Active;
      }
      match = await manager.save(match);

      await manager.update(
        Like,
        { id: In(likeIds) },
        { status: LikeStatus.Matched, matchId: match.id },
      );
      // A CTE so the driver hands back the rows: a bare UPDATE ... RETURNING comes back as a
      // [rows, count] pair from `query`.
      const withdrawn = await manager.query<
        Array<{ senderId: string; receiverId: string; openedAt: Date }>
      >(
        `WITH closed AS (
           UPDATE "likes"
              SET "status" = 'withdrawn', "closed_reason" = 'matched', "closed_at" = now(),
                  "match_id" = $1, "updated_at" = now()
            WHERE "status" = 'active'
              AND ("sender_id" = ANY($2::uuid[]) OR "receiver_id" = ANY($2::uuid[]))
              AND "id" <> ALL($3::uuid[])
            RETURNING "sender_id" AS "senderId", "receiver_id" AS "receiverId",
                      "opened_at" AS "openedAt"
         ) SELECT * FROM closed`,
        [match.id, [userAId, userBId], likeIds],
      );
      const date = await this.dates.createConfirmedDateForMatch(
        u1,
        u2,
        meetAt,
        manager,
      );
      return { match, withdrawn, date };
    });
  }

  /**
   * Closes every open like for which no date fits any more (`no_overlap`, Search 03):
   * the recipient sees it as Out of time, and it stops counting on the badge. Run once a minute by
   * the like-expiry job. State-guarded, so a retry or a double run closes nothing twice.
   */
  async withdrawNoOverlap(now: Date = new Date()): Promise<number> {
    const open = await this.likes.find({
      where: { status: LikeStatus.Active },
      select: { id: true, senderId: true, receiverId: true },
    });
    if (open.length === 0) return 0;
    const people = [
      ...new Set(open.flatMap((l) => [l.senderId, l.receiverId])),
    ];
    const [spans, config] = await Promise.all([
      this.search.liveSpansOf(people, now),
      this.rankerConfig.current(),
    ]);
    const gone = open.filter(
      (l) =>
        meetTime(
          spans.get(l.senderId) ?? [],
          spans.get(l.receiverId) ?? [],
          now,
          config,
        ) == null,
    );
    if (gone.length === 0) return 0;
    return this.search.closeLikes(
      gone.map((l) => l.id),
      LikeCloseReason.NoOverlap,
      null,
      now,
    );
  }

  /**
   * The discovery feed: nearby, available, eligible profiles the viewer has not already liked.
   * Centres on the viewer's own active check-in location. Returns derived distance, never coordinates.
   */
  async getDiscovery(
    userId: string,
    radiusMeters: number = DEFAULT_DISCOVERY_RADIUS_METERS,
  ): Promise<Array<{ profile: Profile; distanceMeters: number }>> {
    // A person is out of the pool while they still owe a review on a live date (locked until review).
    if (await this.dates.isLockedFromMatching(userId)) return [];

    const center = await this.activeCenter(userId);
    if (!center) return []; // Not checked in / not available → nothing to discover.

    const nearby = await this.checkIns.findNearbyAvailable({
      center,
      radiusMeters,
      excludeUserId: userId,
      // Safety (Epic 12, SHOWUP-77): hide anyone blocked in either direction.
      blockedUserIds: await this.safety.blockedUserIdsFor(userId),
    });
    if (nearby.length === 0) return [];

    const likedRows = await this.likes.find({
      where: { senderId: userId },
      select: { receiverId: true },
    });
    const alreadyLiked = new Set(likedRows.map((r) => r.receiverId));

    const distanceByUser = new Map(
      nearby.map((n) => [n.userId, n.distanceMeters]),
    );
    const candidateIds = nearby
      .map((n) => n.userId)
      .filter((id) => !alreadyLiked.has(id));
    if (candidateIds.length === 0) return [];

    // Hide anyone who is themselves locked (mid-date with a review still outstanding).
    const lockedIds = new Set(
      await this.dates.lockedUserIdsAmong(candidateIds),
    );
    const openCandidateIds = candidateIds.filter((id) => !lockedIds.has(id));
    if (openCandidateIds.length === 0) return [];

    // Only surface complete, visible profiles — a profile is not discoverable until it is complete.
    const profiles = await this.profiles.find({
      where: {
        userId: In(openCandidateIds),
        isVisible: true,
        isComplete: true,
      },
    });
    const byUser = new Map(profiles.map((p) => [p.userId, p]));

    // Preserve the nearest-first ordering from the proximity search.
    return openCandidateIds
      .map((id) => byUser.get(id))
      .filter((p): p is Profile => Boolean(p))
      .map((p) => ({
        profile: p,
        distanceMeters: distanceByUser.get(p.userId) ?? 0,
      }));
  }

  /** The viewer's active matches. */
  async listMatches(userId: string): Promise<Match[]> {
    return this.matches.find({
      where: [
        { userAId: userId, status: MatchStatus.Active },
        { userBId: userId, status: MatchStatus.Active },
      ],
      order: { createdAt: 'DESC' },
    });
  }

  /** The viewer's current check-in location (lat/lng), or null if they are not available now. */
  private async activeCenter(userId: string): Promise<LatLng | null> {
    const now = new Date();
    const rows = await this.dataSource.query<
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
      [userId, now],
    );
    if (rows.length === 0) return null;
    return { lat: Number(rows[0].lat), lng: Number(rows[0].lng) };
  }
}

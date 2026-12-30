import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { DataSource } from 'typeorm';

import { AppModule } from './../src/app.module';
import { AnalyticsService } from './../src/modules/analytics/analytics.service';
import { DatesService } from './../src/modules/dates/dates.service';
import { Like } from './../src/modules/matching/entities/like.entity';
import { LikeStatus } from './../src/modules/matching/util/match';
import { MatchingService } from './../src/modules/matching/matching.service';
import {
  RANKER_CONFIG_TTL_MS,
  RankerConfigService,
} from './../src/modules/search/ranker/ranker-config.service';
import { LAUNCH_RANKER_CONFIG } from './../src/modules/search/ranker/ranker-config';
import { SearchService } from './../src/modules/search/search.service';

/**
 * When a match can happen and its meet time (Matching 01 update, SHOWUP-222), against a real
 * database: worked examples 9 to 12, on two people who both chose 18:00-22:00. The clock is passed
 * in, so 20:20 is 20:20 whenever this runs.
 */
const BERLIN = { lat: 52.4862, lng: 13.4247 };

describe('Matching 01: the meet time (e2e)', () => {
  let app: INestApplication;
  let db: DataSource;
  let matching: MatchingService;
  let search: SearchService;
  let ana: string;
  let ben: string;

  const day = new Date(Date.now() + 24 * 3_600_000).toISOString().slice(0, 10);
  const at = (hhmm: string) => new Date(`${day}T${hhmm}:00.000Z`);

  const person = async (phone: string, name: string): Promise<string> => {
    const [{ id }] = await db.query(
      `INSERT INTO "users" ("phone", "status") VALUES ($1, 'active') RETURNING "id"`,
      [phone],
    );
    await db.query(
      `INSERT INTO "profiles" ("user_id", "display_name", "is_complete", "is_visible", "hidden_fields")
       VALUES ($1, $2, true, true, '{}')`,
      [id, name],
    );
    await db.query(
      `INSERT INTO "check_ins"
         ("user_id", "status", "availability_start", "availability_end", "preparation_minutes",
          "tier", "location")
       VALUES ($1, 'available', $2, $3, 30, 'preferred',
               ST_SetSRID(ST_MakePoint($4, $5), 4326)::geography)`,
      [id, at('18:00'), at('22:00'), BERLIN.lng, BERLIN.lat],
    );
    return id;
  };
  const count = async (table: 'dates' | 'matches'): Promise<number> =>
    (await db.query(`SELECT count(*)::int AS n FROM "${table}"`))[0].n;
  const events = (spy: jest.SpyInstance, name: string) =>
    spy.mock.calls
      .map(([p]) => p as { eventName: string; properties: object })
      .filter((p) => p.eventName === name);

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    await app.init();
    db = app.get(DataSource);
    matching = app.get(MatchingService);
    search = app.get(SearchService);
    ana = await person('+491701235222', 'Ana');
    ben = await person('+491701235223', 'Ben');
    await db.query(
      `INSERT INTO venues (name, location)
       VALUES ('Match time venue', ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography)`,
      [BERLIN.lng, BERLIN.lat],
    );
  });

  beforeEach(async () => {
    await db.query(`DELETE FROM "dates"`);
    await db.query(`DELETE FROM "matches"`);
    await db.query(`DELETE FROM "likes"`);
    await matching.sendLike(ana, { targetUserId: ben }, at('14:00'));
  });

  afterEach(() => jest.restoreAllMocks());

  afterAll(async () => {
    await db.query(`DELETE FROM venues WHERE name = 'Match time venue'`);
    await app.close();
  });

  it('example 9: a like of 14:00 confirmed at 20:20 makes the date at 21:30', async () => {
    const spy = jest.spyOn(app.get(AnalyticsService), 'trackServerEvent');
    const { match } = await matching.sendLike(
      ben,
      { targetUserId: ana },
      at('20:20'),
    );
    expect(match).toBeDefined();
    const [date] = await app.get(DatesService).listForUser(ana);
    expect(date.scheduledAt).toEqual(at('21:30'));
    expect(date.venueId).toBeTruthy();
    expect(events(spy, 'date_confirmed')).toHaveLength(1);
  });

  it('makes the date when the match comes hours before anyone is free', async () => {
    await matching.sendLike(ben, { targetUserId: ana }, at('14:05'));
    const [date] = await app.get(DatesService).listForUser(ana);
    expect(date.scheduledAt).toEqual(at('18:00'));
    expect(date.venueId).toBeTruthy();
  });

  it('example 10: a confirm at 20:45 is refused no_overlap, though no job has run', async () => {
    const spy = jest.spyOn(app.get(AnalyticsService), 'trackServerEvent');
    const { like, match } = await matching.sendLike(
      ben,
      { targetUserId: ana },
      at('20:45'),
    );
    expect(match).toBeUndefined();
    expect(like).toMatchObject({
      status: 'withdrawn',
      closedReason: 'no_overlap',
    });
    expect(await count('matches')).toBe(0);
    expect(await count('dates')).toBe(0);
    const withdrawn = events(spy, 'like_withdrawn');
    expect(withdrawn).toHaveLength(2);
    for (const e of withdrawn)
      expect(e.properties).toMatchObject({ reason: 'no_overlap' });
  });

  it('example 11: an unanswered like closes just after 20:30, not at it', async () => {
    const spy = jest.spyOn(app.get(AnalyticsService), 'trackServerEvent');
    expect(await matching.withdrawNoOverlap(at('20:30'))).toBe(0);
    expect(await matching.withdrawNoOverlap(at('20:31'))).toBe(1);
    expect(events(spy, 'like_withdrawn').map((e) => e.properties)).toEqual([
      expect.objectContaining({ reason: 'no_overlap' }),
    ]);
  });

  it('example 12: the status call at 19:10 answers 20:15, and no_overlap at 20:31', async () => {
    expect(await search.availability(ben, [ana], 'UTC', at('19:10'))).toEqual([
      {
        userId: ana,
        status: 'available',
        meetAt: at('20:15').toISOString(),
        meetDay: 'today',
      },
    ]);
    expect(await search.availability(ben, [ana], 'UTC', at('20:31'))).toEqual([
      { userId: ana, status: 'no_overlap' },
    ]);
  });

  it('answers a resent confirm with the match it made, and makes nothing twice', async () => {
    const confirm = (hhmm: string) =>
      matching.sendLike(ben, { targetUserId: ana }, at(hhmm));
    const first = await confirm('19:00');
    const again = await confirm('19:01');
    expect(again.match?.id).toBe(first.match!.id);
    expect(again.like.status).toBe('matched');
    expect(await count('matches')).toBe(1);
    expect(await count('dates')).toBe(1);
  });

  it('tells both people they matched when they like each other at the same moment', async () => {
    const likes = app.get(DataSource).getRepository(Like);
    await likes.save(
      likes.create({
        senderId: ben,
        receiverId: ana,
        status: LikeStatus.Active,
      }),
    );
    // Both likes are open and both requests confirm: one makes the match, the other waits for it.
    const answers = await Promise.all([
      matching.sendLike(ana, { targetUserId: ben }, at('19:00')),
      matching.sendLike(ben, { targetUserId: ana }, at('19:00')),
    ]);
    expect(answers[0].match?.id).toBeDefined();
    expect(answers[1].match?.id).toBe(answers[0].match?.id);
    expect(await count('dates')).toBe(1);
  });

  it('matches two people again only after a call-off both answered Match again: Yes', async () => {
    await matching.sendLike(ben, { targetUserId: ana }, at('14:05'));
    const [date] = await app.get(DatesService).listForUser(ana);
    await db.query(`UPDATE "dates" SET "status" = 'called_off'`);
    await db.query(`UPDATE "matches" SET "status" = 'cancelled'`);
    await db.query(
      `INSERT INTO "date_call_offs"
         ("date_id", "requester_id", "requested_at", "deadline", "answer", "answered_at",
          "requester_match_again", "partner_match_again")
       VALUES ($1, $2, now(), $3, 'agree', now(), 'yes', 'no')`,
      [date.id, ana, date.scheduledAt],
    );
    const like = (from: string, to: string) =>
      matching.sendLike(from, { targetUserId: to }, at('15:00'));
    expect((await like(ana, ben)).like.status).toBe('matched');

    await db.query(`UPDATE "date_call_offs" SET "partner_match_again" = 'yes'`);
    expect((await like(ana, ben)).like.status).toBe('active');
    expect((await like(ben, ana)).match).toBeDefined();
    expect(await count('dates')).toBe(2);
  });

  it('never leaves a match without its date', async () => {
    jest
      .spyOn(app.get(DatesService), 'createConfirmedDateForMatch')
      .mockRejectedValueOnce(new Error('no date'));
    await expect(
      matching.sendLike(ben, { targetUserId: ana }, at('19:00')),
    ).rejects.toThrow('no date');
    expect(await count('matches')).toBe(0);
    // Both likes are still open, so sending it again works.
    const { match } = await matching.sendLike(
      ben,
      { targetUserId: ana },
      at('19:00'),
    );
    expect(match).toBeDefined();
    expect(await count('dates')).toBe(1);
  });

  // Last: the service keeps the config it read.
  it('follows a new buffer from ranker_configs with no release', async () => {
    const tuned = {
      ...LAUNCH_RANKER_CONFIG,
      ranker_version: 'e2e-buffer-120',
      meet_buffer_min: 120,
    };
    await db.query(
      `INSERT INTO "ranker_configs" ("version", "config", "active") VALUES ($1, $2, true)`,
      [tuned.ranker_version, JSON.stringify(tuned)],
    );
    await app
      .get(RankerConfigService)
      .current(Date.now() + RANKER_CONFIG_TTL_MS + 1);
    const [answer] = await search.availability(ben, [ana], 'UTC', at('19:10'));
    expect(answer.meetAt).toBe(at('21:15').toISOString());
  });
});

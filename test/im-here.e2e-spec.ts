import { INestApplication, ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { randomUUID } from 'crypto';
import request from 'supertest';
import { DataSource, In, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import { AnalyticsService } from './../src/modules/analytics/analytics.service';
import { COPY_COMMITTED_ARRIVALS } from './../src/database/migrations/1717000041000-DateImHere';
import { DateEntity } from './../src/modules/dates/entities/date.entity';
import { ImHereRemindersService } from './../src/modules/dates/im-here-reminders.service';
import { ArrivalRetentionProcessor } from './../src/modules/dates/jobs/arrival-retention.processor';
import { ImHereRetentionProcessor } from './../src/modules/dates/jobs/im-here-retention.processor';
import { DateStatus } from './../src/modules/dates/util/date-lifecycle';
import {
  imHereCodeSecret,
  issueImHereCode,
} from './../src/modules/dates/util/im-here-code';
import { NotificationDispatchService } from './../src/modules/notifications/services/notification-dispatch.service';
import { Profile } from './../src/modules/profiles/entities/profile.entity';
import { User } from './../src/modules/users/entities/user.entity';
import { pauseImHereReminders } from './pause-im-here-reminders';

/**
 * I'm here (Date 03, SHOWUP-211; spec R1, R5–R10) through the real app against a real database: the
 * PostGIS 50 m check, the window with the 60 s client-clock rule, the date lock, the code, the scan,
 * "{name} is here", the payload block and the migration's copy of committed arrival check-ins. The
 * pure rules are `im-here.spec.ts` / `im-here-code.spec.ts`, the service's paths
 * `im-here.service.spec.ts`.
 */
const PHONES = {
  you: '+491702110001',
  leonie: '+491702110002',
  other: '+491702110003',
};
const VENUE = { name: 'I’m here e2e cafe', lat: 52.5186, lng: 13.3761 };
const MINUTE = 60_000;
/** Metres per degree of latitude near 52.5° N (WGS84 meridian arc, ~111.26 km). */
const M_PER_DEG_LAT = 111_260;
const north = (metres: number) => ({
  latitude: VENUE.lat + metres / M_PER_DEG_LAT,
  longitude: VENUE.lng,
});

interface SentEvent {
  userId: string;
  eventName: string;
  properties?: Record<string, unknown>;
}

describe('I’m here (e2e)', () => {
  let app: INestApplication;
  let events: SentEvent[] = [];
  let pushes: unknown[][] = [];
  let sendPush: jest.SpyInstance;
  let server: ReturnType<INestApplication['getHttpServer']>;
  let db: DataSource;
  let dates: Repository<DateEntity>;
  let venueId: string;
  let dateId: string;
  const token: Record<string, string> = {};
  const id: Record<string, string> = {};

  const as = (who: string) => `Bearer ${token[who]}`;
  const tapBody = (over: Record<string, unknown> = {}) => ({
    ...north(10),
    accuracyM: 9.5,
    entry: 'date_screen',
    clientTime: new Date().toISOString(),
    clientId: randomUUID(),
    ...over,
  });
  const tap = (who: string, body: object = tapBody(), on = () => dateId) =>
    request(server)
      .post(`/dates/${on()}/im-here`)
      .set('Authorization', as(who))
      .send(body);
  const code = (who: string, on = () => dateId) =>
    request(server)
      .get(`/dates/${on()}/im-here/code`)
      .set('Authorization', as(who));
  const scan = (who: string, value: string, on = () => dateId) =>
    request(server)
      .post(`/dates/${on()}/im-here/scan`)
      .set('Authorization', as(who))
      .send({ code: value });
  const confirmPartner = (who: string, on = () => dateId) =>
    request(server)
      .post(`/dates/${on()}/im-here/partner`)
      .set('Authorization', as(who));
  const me = (who: string) =>
    request(server)
      .get('/me/date')
      .query({ tz: 'Europe/Berlin' })
      .set('Authorization', as(who))
      .expect(200);
  const rows = (on = dateId) =>
    db.query<
      Array<{
        user_id: string;
        method: string;
        met: boolean;
        accuracy_m: number | null;
        code_id: string | null;
        confirmed_by_id: string | null;
        lng: number | null;
        lat: number | null;
      }>
    >(
      `SELECT user_id, method, met, accuracy_m, code_id, confirmed_by_id,
              ST_X(location::geometry) AS lng, ST_Y(location::geometry) AS lat
         FROM date_im_here WHERE date_id = $1 ORDER BY created_at, user_id`,
      [on],
    );
  const rowOf = async (who: string) =>
    (await rows()).find((r) => r.user_id === id[who]);

  const signIn = async (who: keyof typeof PHONES) => {
    const start = await request(server)
      .post('/auth/phone/start')
      .send({ phone: PHONES[who] })
      .expect(200);
    const verify = await request(server)
      .post('/auth/phone/verify')
      .send({ phone: PHONES[who], code: start.body.devCode })
      .expect(200);
    token[who] = verify.body.accessToken;
    id[who] = verify.body.user.id;
  };

  /** A confirmed date at the venue whose agreed time is `minutes` from now. */
  const makeDate = async (minutes: number, status = DateStatus.Confirmed) =>
    (
      await dates.save(
        dates.create({
          userAId: id.you,
          userBId: id.leonie,
          scheduledAt: new Date(Date.now() + minutes * MINUTE),
          venueId,
          status,
        }),
      )
    ).id;

  /** No coordinate, accuracy, distance, method, code or person id in an answer. */
  const expectNoLeak = (body: unknown) => {
    const json = JSON.stringify(body);
    for (const banned of [
      // Four decimals: an ISO timestamp has three after its seconds, so it can never match by chance.
      String(VENUE.lat),
      String(VENUE.lng),
      'latitude',
      'longitude',
      'accuracy',
      'distance',
      'metres',
      'method',
      'codeId',
      'code_id',
      'confirmedBy',
      id.you,
      id.leonie,
    ]) {
      expect(json).not.toContain(banned);
    }
  };

  const IM_HERE_KEYS = [
    'closesAt',
    'iceBreakerId',
    'met',
    'opensAt',
    'partnerHere',
    'partnerHereAt',
    'state',
    'window',
  ];

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({ whitelist: true, transform: true }),
    );
    await app.init();
    // The live reminder sweep would push mid-assertion (SHOWUP-211 review I-1).
    await pauseImHereReminders(app);
    server = app.getHttpServer();
    db = app.get(DataSource);
    dates = app.get<Repository<DateEntity>>(getRepositoryToken(DateEntity), {
      strict: false,
    });
    const users = app.get<Repository<User>>(getRepositoryToken(User), {
      strict: false,
    });
    await users.delete({ phone: In(Object.values(PHONES)) });
    for (const who of Object.keys(PHONES) as Array<keyof typeof PHONES>) {
      await signIn(who);
    }
    const profiles = db.getRepository(Profile);
    for (const [who, name] of [
      ['you', 'Max'],
      ['leonie', 'Leonie'],
    ] as const) {
      await profiles.save(
        profiles.create({
          userId: id[who],
          displayName: name,
          dateOfBirth: '1996-01-01',
          isVisible: true,
        }),
      );
    }
    await db.query(`DELETE FROM venues WHERE name = $1`, [VENUE.name]);
    const [venue] = await db.query<Array<{ id: string }>>(
      `INSERT INTO venues (name, location)
       VALUES ($1, ST_SetSRID(ST_MakePoint($2, $3), 4326)::geography) RETURNING id`,
      [VENUE.name, VENUE.lng, VENUE.lat],
    );
    venueId = venue.id;

    jest
      .spyOn(app.get(AnalyticsService), 'trackServerEvent')
      .mockImplementation((p) => {
        events.push(p);
        return Promise.resolve();
      });
    sendPush = jest
      .spyOn(app.get(NotificationDispatchService), 'sendPush')
      .mockImplementation((...args: unknown[]) => {
        pushes.push(args);
        return Promise.resolve({ status: 'sent', delivered: 1 } as never);
      });
  });

  beforeEach(async () => {
    events = [];
    pushes = [];
    sendPush.mockClear();
    await dates
      .createQueryBuilder()
      .delete()
      .where('user_a_id IN (:...ids) OR user_b_id IN (:...ids)', {
        ids: [id.you, id.leonie],
      })
      .execute();
    // Meet in 5 minutes: the window (meet − 10 … + 30) is open now.
    dateId = await makeDate(5);
  });

  afterAll(async () => {
    await dates
      .createQueryBuilder()
      .delete()
      .where('user_a_id IN (:...ids) OR user_b_id IN (:...ids)', {
        ids: [id.you, id.leonie],
      })
      .execute();
    await db.query(`DELETE FROM venues WHERE name = $1`, [VENUE.name]);
    await db.getRepository(User).delete({ phone: In(Object.values(PHONES)) });
    await app.close();
  });

  describe('the GPS tap', () => {
    it('stores a gps fact with the point and accuracy, and answers only the block', async () => {
      const res = await tap('you').expect(200);
      expect(Object.keys(res.body).sort()).toEqual(IM_HERE_KEYS);
      expect(res.body).toMatchObject({
        state: 'you',
        met: false,
        window: 'open',
        partnerHere: false,
        partnerHereAt: null,
        iceBreakerId: null,
      });
      expectNoLeak(res.body);
      const [row] = await rows();
      expect(row).toMatchObject({
        user_id: id.you,
        method: 'gps',
        met: false,
        accuracy_m: 9.5,
        code_id: null,
        confirmed_by_id: null,
      });
      expect(row.lng).toBeCloseTo(VENUE.lng, 5);
      expect(row.lat).toBeCloseTo(north(10).latitude, 5);
    });

    it('a second tap is idempotent: one row, the same state', async () => {
      await tap('you').expect(200);
      const again = await tap('you', tapBody(north(200))).expect(200);
      expect(again.body.state).toBe('you');
      const stored = await rows();
      expect(stored).toHaveLength(1);
      expect(stored[0].lat).toBeCloseTo(north(10).latitude, 5);
    });

    it('two taps at once store one row (serialised under the date lock)', async () => {
      const [a, b] = await Promise.all([tap('you'), tap('you')]);
      expect(a.status).toBe(200);
      expect(b.status).toBe(200);
      expect(await rows()).toHaveLength(1);
    });

    it('measures 50 m on the server: 45 m is stored, 55 m is too_far with nothing stored and no distance', async () => {
      const far = await tap('you', tapBody(north(55))).expect(409);
      expect(far.body.code).toBe('too_far');
      expectNoLeak(far.body);
      expect(JSON.stringify(far.body)).not.toMatch(/\d+(\.\d+)?\s?m\b/);
      expect(await rows()).toHaveLength(0);
      await tap('you', tapBody(north(45))).expect(200);
      expect(await rows()).toHaveLength(1);
    });

    it('pins the PostGIS edge: 50.5 m is refused, 49.5 m is stored', async () => {
      // The WGS84 meridian arc near 52.5° N is about 111 277 m per degree, so the constant above puts
      // these points about 8 mm further out than named: still half a metre either side of 50 m.
      const [measured] = await db.query<Array<{ near: number; far: number }>>(
        `SELECT ST_Distance(v.location, ST_SetSRID(ST_MakePoint($2, $3), 4326)::geography) AS near,
                ST_Distance(v.location, ST_SetSRID(ST_MakePoint($2, $4), 4326)::geography) AS far
           FROM venues v WHERE v.id = $1`,
        [venueId, VENUE.lng, north(49.5).latitude, north(50.5).latitude],
      );
      expect(Number(measured.near)).toBeGreaterThan(49.4);
      expect(Number(measured.near)).toBeLessThan(50);
      expect(Number(measured.far)).toBeGreaterThan(50);
      expect(Number(measured.far)).toBeLessThan(50.6);

      const far = await tap('you', tapBody(north(50.5))).expect(409);
      expect(far.body.code).toBe('too_far');
      expect(await rows()).toHaveLength(0);
      await tap('you', tapBody(north(49.5))).expect(200);
      expect(await rows()).toHaveLength(1);
    });

    it('refuses a fix worse than 100 m as inaccurate with nothing stored; 40 m at the point is stored', async () => {
      const bad = await tap('you', tapBody({ accuracyM: 1500 })).expect(409);
      expect(bad.body.code).toBe('inaccurate');
      expectNoLeak(bad.body);
      expect(await rows()).toHaveLength(0);
      await tap('you', tapBody({ accuracyM: 40 })).expect(200);
      expect(await rows()).toHaveLength(1);
    });

    it('a date with no meeting point is too_far', async () => {
      await dates.update({ id: dateId }, { venueId: null });
      expect((await tap('you').expect(409)).body.code).toBe('too_far');
      expect(await rows()).toHaveLength(0);
    });

    it('refuses outside_window before meet − 10, storing nothing', async () => {
      const early = await makeDate(60);
      const res = await tap('you', tapBody(), () => early).expect(409);
      expect(res.body.code).toBe('outside_window');
      expect(await rows(early)).toHaveLength(0);
    });

    it('counts a client time inside the window within 60 s of the server, after the window closed', async () => {
      // The window closed 20 s ago; the phone tapped 30 s ago (inside it, 30 s off).
      await dates.update(
        { id: dateId },
        { scheduledAt: new Date(Date.now() - 30 * MINUTE - 20_000) },
      );
      const res = await tap(
        'you',
        tapBody({ clientTime: new Date(Date.now() - 30_000).toISOString() }),
      ).expect(200);
      expect(res.body).toMatchObject({ state: 'you', window: 'closed' });
    });

    it('ignores a client time more than 60 s off: the server decides', async () => {
      // The window closed 20 s ago; the phone claims a time 2 min ago (inside it, but 120 s off).
      await dates.update(
        { id: dateId },
        { scheduledAt: new Date(Date.now() - 30 * MINUTE - 20_000) },
      );
      const res = await tap(
        'you',
        tapBody({
          clientTime: new Date(Date.now() - 2 * MINUTE).toISOString(),
        }),
      ).expect(409);
      expect(res.body.code).toBe('outside_window');
      expect(await rows()).toHaveLength(0);
    });

    it('refuses a trusted client time before the window even when the server is inside it', async () => {
      // The window opened 20 s ago; the phone tapped 30 s ago (trusted: 30 s off, but before it).
      await dates.update(
        { id: dateId },
        { scheduledAt: new Date(Date.now() + 10 * MINUTE - 20_000) },
      );
      const res = await tap(
        'you',
        tapBody({ clientTime: new Date(Date.now() - 30_000).toISOString() }),
      ).expect(409);
      expect(res.body.code).toBe('outside_window');
      expect(await rows()).toHaveLength(0);
    });

    it('refuses not_active on a date that is over', async () => {
      await dates.update({ id: dateId }, { status: DateStatus.Ended });
      expect((await tap('you').expect(409)).body.code).toBe('not_active');
      expect(await rows()).toHaveLength(0);
    });

    it('403 for a person not on the date; 400 for a body without a valid point or time', async () => {
      await tap('other').expect(403);
      await tap('you', tapBody({ latitude: 123 })).expect(400);
      await tap('you', tapBody({ clientTime: 'yesterday' })).expect(400);
      await tap('you', tapBody({ entry: 'wrapup' })).expect(400);
      expect(await rows()).toHaveLength(0);
    });

    it('accepts every §41 entry', async () => {
      for (const entry of [
        'date_screen',
        'coordinate_card',
        'chat_chip',
        'report',
      ]) {
        await dates
          .createQueryBuilder()
          .delete()
          .where('id = :id', { id: dateId })
          .execute();
        dateId = await makeDate(5);
        await tap('you', tapBody({ entry })).expect(200);
      }
    });
  });

  describe('the code and the scan', () => {
    it('issues a compact code for the caller, valid until meet + 2 h', async () => {
      const res = await code('you').expect(200);
      expect(Object.keys(res.body).sort()).toEqual(['code', 'expiresAt']);
      expect(res.body.code).toMatch(/^[A-Za-z0-9_-]{71}$/);
      const [d] = await dates.findBy({ id: dateId });
      expect(new Date(res.body.expiresAt).getTime()).toBe(
        Math.floor((d.scheduledAt.getTime() + 120 * MINUTE) / 1000) * 1000,
      );
      expect(JSON.stringify(res.body)).not.toContain(String(VENUE.lat));
    });

    it('a valid scan confirms both, met for a fact; each sees Q with a different ice breaker', async () => {
      const yours = (await code('you').expect(200)).body.code as string;
      const res = await scan('leonie', yours).expect(200);
      expect(res.body).toMatchObject({
        state: 'both',
        met: true,
        partnerHere: true,
      });
      expectNoLeak(res.body);
      const stored = await rows();
      expect(stored).toHaveLength(2);
      for (const r of stored) {
        expect(r).toMatchObject({ method: 'scan', met: true, lng: null });
        expect(r.code_id).toMatch(/^[0-9a-f]{32}$/);
        expect(yours).not.toContain(r.code_id);
      }
      const you = (await me('you')).body.date.imHere;
      const leonie = (await me('leonie')).body.date.imHere;
      expect(you).toMatchObject({ state: 'both', met: true });
      expect(leonie).toMatchObject({ state: 'both', met: true });
      expect(you.iceBreakerId).toMatch(/^ib_\d{3}$/);
      expect(leonie.iceBreakerId).toMatch(/^ib_\d{3}$/);
      expect(you.iceBreakerId).not.toBe(leonie.iceBreakerId);
      const listed = await request(server)
        .get('/ice-breakers')
        .set('Authorization', as('you'))
        .expect(200);
      const ids = (listed.body.items as Array<{ id: string }>).map((i) => i.id);
      expect(ids).toContain(you.iceBreakerId);
      expect(ids).toContain(leonie.iceBreakerId);
    });

    it('never rewrites a stored GPS fact: the scanned person keeps gps and gains met', async () => {
      await tap('you').expect(200);
      const yours = (await code('you').expect(200)).body.code as string;
      await scan('leonie', yours).expect(200);
      const you = await rowOf('you');
      expect(you).toMatchObject({ method: 'gps', met: true, code_id: null });
      expect(you!.lat).toBeCloseTo(north(10).latitude, 5);
      expect(await rowOf('leonie')).toMatchObject({
        method: 'scan',
        met: true,
      });
    });

    it('works after + 30 until the date ends', async () => {
      await dates.update(
        { id: dateId },
        { scheduledAt: new Date(Date.now() - 45 * MINUTE) },
      );
      const yours = (await code('you').expect(200)).body.code as string;
      const res = await scan('leonie', yours).expect(200);
      expect(res.body).toMatchObject({
        state: 'both',
        met: true,
        window: 'closed',
      });
    });

    it('refuses bad_code and stores nothing: your own code, another date’s, garbage', async () => {
      const own = (await code('leonie').expect(200)).body.code as string;
      expect((await scan('leonie', own).expect(409)).body.code).toBe(
        'bad_code',
      );

      const otherDate = await makeDate(5);
      const foreign = (await code('you', () => otherDate).expect(200)).body
        .code as string;
      expect((await scan('leonie', foreign).expect(409)).body.code).toBe(
        'bad_code',
      );

      for (const junk of ['', 'hello', 'x'.repeat(71), `${own}x`]) {
        expect((await scan('leonie', junk).expect(409)).body.code).toBe(
          'bad_code',
        );
      }
      expect(await rows()).toHaveLength(0);
      expect(await rows(otherDate)).toHaveLength(0);
    });

    it('refuses an expired code (signed by the server, its expiry passed) with bad_code', async () => {
      const config = app.get(ConfigService);
      const expired = issueImHereCode(
        {
          dateId,
          userId: id.you,
          expiresAt: new Date(Date.now() - 1_000),
        },
        imHereCodeSecret({
          secret: config.get<string>('IM_HERE_CODE_SECRET'),
          nodeEnv: config.get<string>('app.env'),
        }),
      );
      expect((await scan('leonie', expired).expect(409)).body.code).toBe(
        'bad_code',
      );
      expect(await rows()).toHaveLength(0);
    });

    it('refuses a scan once the date is past meet + 2 h: not_active', async () => {
      await dates.update(
        { id: dateId },
        { scheduledAt: new Date(Date.now() - 100 * MINUTE) },
      );
      const yours = (await code('you').expect(200)).body.code as string;
      await dates.update(
        { id: dateId },
        { scheduledAt: new Date(Date.now() - 125 * MINUTE) },
      );
      expect((await scan('leonie', yours).expect(409)).body.code).toBe(
        'not_active',
      );
      expect(await rows()).toHaveLength(0);
    });

    it('a code is not issued before meet − 10: outside_window', async () => {
      const early = await makeDate(60);
      expect((await code('you', () => early).expect(409)).body.code).toBe(
        'outside_window',
      );
    });

    it('a code for a date that is over is not issued', async () => {
      await dates.update({ id: dateId }, { status: DateStatus.Ended });
      expect((await code('you').expect(409)).body.code).toBe('not_active');
    });

    it('a person not on the date cannot scan or get a code', async () => {
      const yours = (await code('you').expect(200)).body.code as string;
      await scan('other', yours).expect(403);
      await code('other').expect(403);
      expect(await rows()).toHaveLength(0);
    });
  });

  describe('"{name} is here"', () => {
    it('needs your own I’m here first: not_yet_here', async () => {
      expect((await confirmPartner('you').expect(409)).body.code).toBe(
        'not_yet_here',
      );
      expect(await rows()).toHaveLength(0);
    });

    it('confirms the other person: partner, confirmed by the caller, met on both', async () => {
      await tap('you').expect(200);
      const res = await confirmPartner('you').expect(200);
      expect(res.body).toMatchObject({ state: 'both', met: true });
      expectNoLeak(res.body);
      expect(await rowOf('leonie')).toMatchObject({
        method: 'partner',
        met: true,
        confirmed_by_id: id.you,
        lng: null,
      });
      expect(await rowOf('you')).toMatchObject({ method: 'gps', met: true });
      const hers = (await me('leonie')).body.date.imHere;
      expect(hers).toMatchObject({ state: 'both', met: true });
      // A repeat changes nothing.
      await confirmPartner('you').expect(200);
      expect(await rows()).toHaveLength(2);
    });
  });

  describe('the payload block', () => {
    it('carries only the R5 keys, before the window and once open', async () => {
      await dates.update(
        { id: dateId },
        { scheduledAt: new Date(Date.now() + 60 * MINUTE) },
      );
      const before = (await me('you')).body.date.imHere;
      expect(Object.keys(before).sort()).toEqual(IM_HERE_KEYS);
      expect(before).toMatchObject({
        state: 'none',
        met: false,
        window: 'before',
        partnerHere: false,
        partnerHereAt: null,
        iceBreakerId: null,
      });
      expect(new Date(before.opensAt).getTime()).toBeGreaterThan(Date.now());
      expectNoLeak(before);
    });

    it('both by GPS: both confirmed, met false, still two different ice breakers', async () => {
      await tap('you').expect(200);
      const second = await tap('leonie').expect(200);
      expect(second.body).toMatchObject({ state: 'both', met: false });
      const you = (await me('you')).body.date.imHere;
      const leonie = (await me('leonie')).body.date.imHere;
      expect(you).toMatchObject({ state: 'both', met: false });
      expect(you.iceBreakerId).not.toBeNull();
      expect(you.iceBreakerId).not.toBe(leonie.iceBreakerId);
    });

    it('the other person sees partnerHere with state none and the stored time after your tap', async () => {
      const before = Date.now();
      await tap('you').expect(200);
      const hers = (await me('leonie')).body.date.imHere;
      expect(hers).toMatchObject({ state: 'none', partnerHere: true });
      const at = new Date(hers.partnerHereAt as string).getTime();
      expect(at).toBeGreaterThanOrEqual(before - 1_000);
      expect(at).toBeLessThanOrEqual(Date.now() + 1_000);
      const stored = await db.query<Array<{ created_at: Date }>>(
        `SELECT created_at FROM date_im_here WHERE date_id = $1 AND user_id = $2`,
        [dateId, id.you],
      );
      expect(hers.partnerHereAt).toBe(stored[0].created_at.toISOString());
      // Your own view never carries your own time as the partner's.
      expect((await me('you')).body.date.imHere).toMatchObject({
        state: 'you',
        partnerHere: false,
        partnerHereAt: null,
      });
      expectNoLeak((await me('leonie')).body.date.imHere);
    });
  });

  describe('after a stored I’m here: arrival_confirmed and the push to the other person', () => {
    const confirmed = () =>
      events.filter((e) => e.eventName === 'arrival_confirmed');

    it('a GPS tap: one event for the tapper (gps, entry, first) and one push to the other person; a repeat fires nothing', async () => {
      await tap('you', tapBody({ entry: 'coordinate_card' })).expect(200);
      expect(confirmed()).toHaveLength(1);
      expect(confirmed()[0].userId).toBe(id.you);
      expect(confirmed()[0].properties).toMatchObject({
        date_id: dateId,
        method: 'gps',
        entry: 'coordinate_card',
        is_first: true,
        both_confirmed: false,
        met: false,
      });
      expect(typeof confirmed()[0].properties?.minutes_vs_start).toBe('number');
      expect(pushes).toEqual([
        [
          id.leonie,
          'date_partner_here',
          { name: 'Max' },
          { type: 'date_partner_here', dateId },
        ],
      ]);

      await tap('you').expect(200);
      expect(confirmed()).toHaveLength(1);
      expect(pushes).toHaveLength(1);

      // The second person's tap makes both confirmed, and tells the first.
      await tap('leonie').expect(200);
      expect(confirmed()[1]).toMatchObject({
        userId: id.leonie,
        properties: { is_first: false, both_confirmed: true, met: false },
      });
      expect(pushes[1].slice(0, 3)).toEqual([
        id.you,
        'date_partner_here',
        { name: 'Leonie' },
      ]);
    });

    it('a scan fires it for both people, met, with no entry; one push, to the code owner', async () => {
      const yours = (await code('you').expect(200)).body.code as string;
      await scan('leonie', yours).expect(200);
      expect(confirmed().map((e) => e.userId)).toEqual([id.leonie, id.you]);
      for (const e of confirmed()) {
        expect(e.properties).toMatchObject({
          method: 'scan',
          entry: null,
          met: true,
        });
      }
      expect(confirmed().filter((e) => e.properties?.is_first)).toHaveLength(1);
      expect(
        confirmed().filter((e) => e.properties?.both_confirmed),
      ).toHaveLength(1);
      expect(pushes).toHaveLength(1);
      expect(pushes[0].slice(0, 2)).toEqual([id.you, 'date_partner_here']);
    });

    it('"{name} is here" fires one, for the confirmed person, and pushes that person', async () => {
      await tap('you').expect(200);
      events = [];
      pushes = [];
      await confirmPartner('you').expect(200);
      expect(confirmed()).toHaveLength(1);
      expect(confirmed()[0]).toMatchObject({
        userId: id.leonie,
        properties: {
          method: 'partner',
          entry: null,
          is_first: false,
          both_confirmed: true,
          met: true,
        },
      });
      expect(pushes).toHaveLength(1);
      expect(pushes[0].slice(0, 3)).toEqual([
        id.leonie,
        'date_partner_here',
        { name: 'Max' },
      ]);
    });

    it('a refusal fires nothing and pushes nothing', async () => {
      await tap('you', tapBody(north(55))).expect(409);
      await scan('leonie', 'garbage').expect(409);
      await confirmPartner('you').expect(409);
      expect(confirmed()).toHaveLength(0);
      expect(pushes).toHaveLength(0);
    });

    it('a push failure does not fail the write', async () => {
      sendPush.mockRejectedValueOnce(new Error('fcm down'));
      const res = await tap('you').expect(200);
      expect(res.body.state).toBe('you');
      expect(sendPush).toHaveBeenCalledTimes(1);
      expect(await rows()).toHaveLength(1);
    });

    it('neither the event nor the push carries a coordinate, a distance, the code or the other person’s id', async () => {
      await tap('you').expect(200);
      const yours = (await code('you').expect(200)).body.code as string;
      await scan('leonie', yours).expect(200);
      for (const e of confirmed()) {
        const json = JSON.stringify(e.properties);
        for (const banned of [
          String(VENUE.lat),
          String(VENUE.lng),
          'latitude',
          'accuracy',
          'distance',
          'metres',
          yours,
          id.you,
          id.leonie,
        ]) {
          expect(json).not.toContain(banned);
        }
      }
      for (const [, , params, data] of pushes) {
        expect(JSON.stringify([params, data])).not.toMatch(
          new RegExp(`${VENUE.lat}|${id.you}|${id.leonie}`),
        );
      }
    });
  });

  describe('the reminders (meet − 10 and meet + 5, once, only without an I’m here)', () => {
    const sweep = (at: Date) =>
      app.get(ImHereRemindersService, { strict: false }).sendDue(at);
    const meetOf = async () =>
      (await dates.findOneByOrFail({ id: dateId })).scheduledAt;
    const sent = () =>
      pushes.map(([userId, type]) => ({ userId, type }) as const);

    it('at meet − 10 both get the open push once; a second run sends nothing', async () => {
      const meet = await meetOf();
      const at = new Date(meet.getTime() - 10 * MINUTE);
      expect(await sweep(at)).toBe(2);
      expect(sent()).toEqual(
        expect.arrayContaining([
          { userId: id.you, type: 'date_im_here_open' },
          { userId: id.leonie, type: 'date_im_here_open' },
        ]),
      );
      const [, , params, data] = pushes.find((p) => p[0] === id.you)!;
      expect(params).toEqual({ name: 'Leonie' });
      expect(data).toEqual({ type: 'date_im_here_open', dateId });
      expect(await sweep(at)).toBe(0);
      expect(await sweep(new Date(at.getTime() + MINUTE))).toBe(0);
      expect(pushes).toHaveLength(2);
    });

    it('one minute before meet − 10 nothing is due', async () => {
      const meet = await meetOf();
      expect(await sweep(new Date(meet.getTime() - 11 * MINUTE))).toBe(0);
      expect(pushes).toHaveLength(0);
    });

    it('at meet + 5 only the person without an I’m here is nudged, once', async () => {
      await tap('you').expect(200);
      pushes = [];
      const meet = await meetOf();
      const at = new Date(meet.getTime() + 5 * MINUTE);
      expect(await sweep(at)).toBe(1);
      expect(sent()).toEqual([
        { userId: id.leonie, type: 'date_im_here_nudge' },
      ]);
      expect(await sweep(new Date(at.getTime() + 10 * MINUTE))).toBe(0);
      const rows = await db.query<Array<{ user_id: string; kind: string }>>(
        `SELECT user_id, kind FROM date_im_here_reminders WHERE date_id = $1`,
        [dateId],
      );
      expect(rows).toEqual([{ user_id: id.leonie, kind: 'nudge_push' }]);
    });

    it('a date that is over is reminded of nothing', async () => {
      await dates.update({ id: dateId }, { status: DateStatus.Ended });
      const meet = await meetOf();
      expect(await sweep(new Date(meet.getTime() - 5 * MINUTE))).toBe(0);
      expect(await sweep(new Date(meet.getTime() + 6 * MINUTE))).toBe(0);
      expect(pushes).toHaveLength(0);
    });
  });

  describe('retention: the point goes after a year, the fact stays (ruling T1-2)', () => {
    const purge = (now: Date) =>
      app.get(ImHereRetentionProcessor, { strict: false }).purgeExpired(now);
    const full = () =>
      db.query<
        Array<{
          user_id: string;
          method: string;
          has_location: boolean;
          accuracy_m: number | null;
          location_purged_at: Date | null;
        }>
      >(
        `SELECT user_id, method, location IS NOT NULL AS has_location, accuracy_m, location_purged_at
           FROM date_im_here WHERE date_id = $1 ORDER BY user_id`,
        [dateId],
      );

    it('clears the point and accuracy of a GPS row a year and a second old, keeps a younger one and every row', async () => {
      await tap('you').expect(200);
      await tap('leonie').expect(200);
      const now = new Date('2027-12-08T19:00:00.000Z');
      await db.query(
        `UPDATE date_im_here SET created_at = CASE WHEN user_id = $2 THEN $3::timestamptz ELSE $4::timestamptz END
          WHERE date_id = $1`,
        [
          dateId,
          id.you,
          new Date('2026-12-08T18:59:59.000Z'),
          new Date('2026-12-08T19:00:01.000Z'),
        ],
      );
      expect(await purge(now)).toBe(1);
      const byUser = new Map((await full()).map((r) => [r.user_id, r]));
      expect(byUser.get(id.you)).toMatchObject({
        method: 'gps',
        has_location: false,
        accuracy_m: null,
      });
      expect(byUser.get(id.you)!.location_purged_at).toEqual(now);
      expect(byUser.get(id.leonie)).toMatchObject({
        has_location: true,
        accuracy_m: 9.5,
        location_purged_at: null,
      });
      // The fact stands: both are still confirmed, and a second run clears nothing.
      expect((await me('you')).body.date.imHere.state).toBe('both');
      expect(await purge(now)).toBe(0);
    });

    it('leaves scan and partner rows (no point) alone', async () => {
      const yours = (await code('you').expect(200)).body.code as string;
      await scan('leonie', yours).expect(200);
      await db.query(
        `UPDATE date_im_here SET created_at = now() - interval '2 years' WHERE date_id = $1`,
        [dateId],
      );
      expect(await purge(new Date())).toBe(0);
      for (const r of await full()) {
        expect(r.location_purged_at).toBeNull();
      }
    });

    it('the relaxed check: a GPS row may lack its point only once purged', async () => {
      const insert = (purgedAt: Date | null) =>
        db.query(
          `INSERT INTO date_im_here (date_id, user_id, method, location_purged_at)
           VALUES ($1, $2, 'gps', $3)`,
          [dateId, id.you, purgedAt],
        );
      await expect(insert(null)).rejects.toThrow(
        /CHK_date_im_here_gps_location/,
      );
      await insert(new Date());
      expect(await full()).toHaveLength(1);
    });
  });

  describe('the migration', () => {
    it('copies only committed arrival check-ins, as gps facts, and leaves the old rows alone', async () => {
      const arrival = (who: string, committed: boolean) =>
        db.query(
          `INSERT INTO date_arrival_check_ins
             (date_id, user_id, location, accuracy_m, entry, client_id, checked_in_at, committed_at)
           VALUES ($1, $2, ST_SetSRID(ST_MakePoint($3, $4), 4326)::geography, 7,
                   'date_screen', $5, now() - interval '3 minutes', $6)`,
          [
            dateId,
            id[who],
            VENUE.lng,
            VENUE.lat,
            randomUUID(),
            committed ? new Date() : null,
          ],
        );
      await arrival('you', true);
      await arrival('leonie', false);
      await db.query(COPY_COMMITTED_ARRIVALS);
      await db.query(COPY_COMMITTED_ARRIVALS); // a second run copies nothing more

      const stored = await rows();
      expect(stored).toHaveLength(1);
      expect(stored[0]).toMatchObject({
        user_id: id.you,
        method: 'gps',
        met: false,
        accuracy_m: 7,
      });
      expect(stored[0].lat).toBeCloseTo(VENUE.lat, 5);
      const old = await db.query<Array<{ n: string }>>(
        `SELECT count(*) AS n FROM date_arrival_check_ins WHERE date_id = $1`,
        [dateId],
      );
      expect(Number(old[0].n)).toBe(2);
      expect((await me('you')).body.date.imHere.state).toBe('you');
    });

    it('the old table keeps its retention sweep: a row a year and a second old goes, one a second younger stays', async () => {
      // Ported from the retired arrival e2e (SHOWUP-195): the table is not dropped, so its sweep stays.
      const now = new Date('2027-06-15T12:00:00.000Z');
      const old = new Date('2026-06-15T11:59:59.000Z');
      const young = new Date('2026-06-15T12:00:01.000Z');
      for (const [who, at] of [
        ['you', old],
        ['leonie', young],
      ] as const) {
        await db.query(
          `INSERT INTO date_arrival_check_ins
             (date_id, user_id, location, entry, client_id, checked_in_at)
           VALUES ($1, $2, ST_SetSRID(ST_MakePoint($3, $4), 4326)::geography,
                   'date_screen', $5, $6)`,
          [dateId, id[who], VENUE.lng, VENUE.lat, randomUUID(), at],
        );
      }
      const sweep = app.get(ArrivalRetentionProcessor, { strict: false });
      expect(await sweep.deleteExpired(now)).toBe(1);
      const left = await db.query<Array<{ user_id: string }>>(
        `SELECT user_id FROM date_arrival_check_ins WHERE date_id = $1`,
        [dateId],
      );
      expect(left.map((r) => r.user_id)).toEqual([id.leonie]);
      expect(await sweep.deleteExpired(now)).toBe(0);
    });
  });
});

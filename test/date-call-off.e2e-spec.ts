import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { randomUUID } from 'crypto';
import request from 'supertest';
import { DataSource, In, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import { AnalyticsService } from './../src/modules/analytics/analytics.service';
import { DEV_PARTNER_PHONE } from './../src/modules/date-screen/date-dev.service';
import { CallOffService } from './../src/modules/dates/call-off.service';
import { DateTimeoutService } from './../src/modules/dates/date-timeout.service';
import { DateEntity } from './../src/modules/dates/entities/date.entity';
import { ShowUpRecordService } from './../src/modules/dates/show-up-record.service';
import { DateStatus } from './../src/modules/dates/util/date-lifecycle';
import { NotificationDispatchService } from './../src/modules/notifications/services/notification-dispatch.service';
import { SearchService } from './../src/modules/search/search.service';
import { User } from './../src/modules/users/entities/user.entity';

/**
 * Date 11, Call it off together (SHOWUP-215): through the real app and database. The pure rules are
 * `util/call-off.spec.ts`; the service rules with mocks are `call-off.service.spec.ts` and
 * `date-cancel.service.spec.ts`. Max is the person who cannot make it (the requester), Leonie decides,
 * Anna is a control who is always found.
 */
const PHONES = {
  max: '+491701980201',
  leonie: '+491701980202',
  anna: '+491701980203',
};
const MINUTE = 60_000;
const BERLIN = { lat: 52.4862, lng: 13.4247 };
const TZ = 'Europe/Berlin';
const CANT_MAKE_IT = "I can't make it today, something came up";
const CARD_CANCEL =
  "I can't make it today, something came up and I am so sorry.";

interface SentEvent {
  userId: string;
  eventName: string;
  properties?: Record<string, unknown>;
}

describe('Date 11 call it off together (e2e)', () => {
  let app: INestApplication;
  let server: ReturnType<INestApplication['getHttpServer']>;
  let db: DataSource;
  let dates: Repository<DateEntity>;
  let events: SentEvent[];
  const token: Record<string, string> = {};
  const id: Record<string, string> = {};
  let dateId: string;

  const as = (who: string) => `Bearer ${token[who]}`;
  const named = (name: string) => events.filter((e) => e.eventName === name);
  const hour = (hoursAhead: number) => {
    const d = new Date();
    d.setUTCMinutes(0, 0, 0);
    return new Date(d.getTime() + hoursAhead * 3_600_000);
  };
  const signUp = async (who: keyof typeof PHONES) => {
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

  const say = (who: string, reason: string | undefined, body: string) =>
    request(server)
      .post(`/dates/${dateId}/chat`)
      .set('Authorization', as(who))
      .send(reason ? { reason, body } : { body });
  const cantMakeIt = (who = 'max') => say(who, 'cant_make_it', CANT_MAKE_IT);
  const requestCallOff = (who = 'max') =>
    request(server)
      .post(`/dates/${dateId}/call-off`)
      .set('Authorization', as(who));
  const answer = (who: string, ans: 'agree' | 'keep', entry = 'chat') =>
    request(server)
      .post(`/dates/${dateId}/call-off/answer`)
      .set('Authorization', as(who))
      .send({ answer: ans, entry });
  const matchAgain = (who: string, ans: 'yes' | 'no') =>
    request(server)
      .post(`/dates/${dateId}/match-again`)
      .set('Authorization', as(who))
      .send({ answer: ans });
  const seen = (who: string) =>
    request(server)
      .post(`/dates/${dateId}/ended/seen`)
      .set('Authorization', as(who))
      .expect(204);
  const cancel = (who: string, body: object) =>
    request(server)
      .post(`/dates/${dateId}/cancel`)
      .set('Authorization', as(who))
      .send(body);
  const me = async (who: string) =>
    (
      await request(server)
        .get('/me/date')
        .query({ tz: TZ })
        .set('Authorization', as(who))
        .expect(200)
    ).body;
  const dateRow = () => dates.findOneByOrFail({ id: dateId });
  const callOffRow = async () =>
    (
      await db.query<Array<Record<string, unknown>>>(
        `SELECT * FROM date_call_offs WHERE date_id = $1`,
        [dateId],
      )
    )[0];
  const imHere = (who: string) =>
    db.query(
      `INSERT INTO date_im_here (date_id, user_id, method, location)
       VALUES ($1, $2, 'gps', ST_SetSRID(ST_MakePoint(13.42, 52.5), 4326)::geography)`,
      [dateId, id[who]],
    );
  const moveMeetTo = (minutes: number) =>
    dates.update(
      { id: dateId },
      { scheduledAt: new Date(Date.now() + minutes * MINUTE) },
    );
  const matchStatus = async () =>
    (
      await db.query<Array<{ status: string }>>(
        `SELECT status FROM matches WHERE user_a_id = ANY($1::uuid[])`,
        [[id.max, id.leonie]],
      )
    )[0].status;
  const clearPair = async () => {
    await db.query(
      `DELETE FROM date_pair_blocks WHERE user_low = ANY($1::uuid[])`,
      [[id.max, id.leonie]],
    );
    await dates
      .createQueryBuilder()
      .delete()
      .where('user_a_id IN (:...ids) OR user_b_id IN (:...ids)', {
        ids: [id.max, id.leonie],
      })
      .execute();
    await db.query(`DELETE FROM matches WHERE user_a_id = ANY($1::uuid[])`, [
      [id.max, id.leonie],
    ]);
  };
  /** A confirmed date whose agreed time is `minutes` from now, with an active match. */
  const newDate = async (minutes: number) => {
    await clearPair();
    const [a, b] = [id.max, id.leonie].sort();
    await db.query(
      `INSERT INTO matches (user_a_id, user_b_id, status) VALUES ($1, $2, 'active')`,
      [a, b],
    );
    dateId = (
      await dates.save(
        dates.create({
          userAId: id.max,
          userBId: id.leonie,
          scheduledAt: new Date(Date.now() + minutes * MINUTE),
          status: DateStatus.Confirmed,
        }),
      )
    ).id;
  };
  /** A fresh date after Max said so and asked, ready for Leonie to answer. */
  const requested = async (minutes = 60) => {
    await newDate(minutes);
    await cantMakeIt().expect(201);
    await requestCallOff().expect(200);
  };

  async function person(opts: {
    userId: string;
    name: string;
    north: number;
    hours: [number, number];
    gender: 'woman' | 'man';
  }): Promise<void> {
    await db.query(
      `INSERT INTO "profiles"
         ("user_id", "display_name", "date_of_birth", "gender", "orientation", "is_complete",
          "is_visible", "hidden_fields")
       VALUES ($1, $2, '1998-03-01', $3, 'straight', true, true, '{}')
       ON CONFLICT ("user_id") DO UPDATE SET
         "display_name" = EXCLUDED."display_name", "date_of_birth" = EXCLUDED."date_of_birth",
         "gender" = EXCLUDED."gender", "orientation" = EXCLUDED."orientation",
         "is_complete" = true`,
      [opts.userId, opts.name, opts.gender],
    );
    await db.query(
      `INSERT INTO "profile_photos" ("user_id", "storage_key", "content_type", "position")
       VALUES ($1, $2, 'image/jpeg', 0)`,
      [opts.userId, `${opts.userId}/photo-0.jpg`],
    );
    const [window] = await db.query(
      `INSERT INTO "check_in_windows"
         ("user_id", "opened_at", "committed_at", "closes_at", "motivation", "vibes")
       VALUES ($1, now() - interval '1 hour', now() - interval '1 hour',
               now() + interval '47 hours', 'long_term',
               ARRAY['coffee_chat']::check_in_vibe_enum[])
       RETURNING "id"`,
      [opts.userId],
    );
    await db.query(
      `INSERT INTO "check_ins"
         ("user_id", "status", "availability_start", "availability_end", "preparation_minutes",
          "check_in_window_id", "tier", "location")
       VALUES ($1, 'available', $2, $3, 30, $4, 'preferred',
               ST_SetSRID(ST_MakePoint($5, $6), 4326)::geography)`,
      [
        opts.userId,
        hour(opts.hours[0]),
        hour(opts.hours[1]),
        window.id,
        BERLIN.lng,
        BERLIN.lat + opts.north,
      ],
    );
  }
  const queueNames = async (who: string) =>
    (
      (
        await request(server)
          .get('/search/queue')
          .query({ tz: TZ })
          .set('Authorization', as(who))
          .expect(200)
      ).body.profiles as Array<{ name: string }>
    ).map((p) => p.name);
  /** Search's own filter 10 read against the database: private to the ranker. */
  const pastPartners = async (who: string, other: string) => {
    const probe: {
      pastDatePartners(
        v: string,
        ids: string[],
        now: Date,
      ): Promise<Set<string>>;
    } = app.get(SearchService);
    return [
      ...(await probe.pastDatePartners(id[who], [id[other]], new Date())),
    ];
  };

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({ whitelist: true, transform: true }),
    );
    await app.init();
    server = app.getHttpServer();
    db = app.get(DataSource);
    dates = app.get<Repository<DateEntity>>(getRepositoryToken(DateEntity), {
      strict: false,
    });
    await app
      .get<Repository<User>>(getRepositoryToken(User), { strict: false })
      .delete({ phone: In([...Object.values(PHONES), DEV_PARTNER_PHONE]) });
    for (const who of Object.keys(PHONES) as Array<keyof typeof PHONES>) {
      await signUp(who);
    }
    await person({
      userId: id.max,
      name: 'Max',
      north: 0,
      hours: [3, 6],
      gender: 'man',
    });
    await person({
      userId: id.leonie,
      name: 'Leonie',
      north: 0.011,
      hours: [4, 6],
      gender: 'woman',
    });
    await person({
      userId: id.anna,
      name: 'Anna',
      north: 0.016,
      hours: [3, 5],
      gender: 'woman',
    });
    for (const who of ['max', 'leonie']) {
      await request(server)
        .put('/dev/plan-tier')
        .set('Authorization', as(who))
        .send({ planTier: 'premium' })
        .expect(204);
    }
    jest
      .spyOn(app.get(AnalyticsService), 'trackServerEvent')
      .mockImplementation((p) => {
        events.push(p);
        return Promise.resolve();
      });
    jest
      .spyOn(app.get(NotificationDispatchService), 'sendPush')
      .mockResolvedValue({ status: 'sent', delivered: 1 });
  });

  beforeEach(async () => {
    events = [];
    await newDate(60);
  });

  afterAll(async () => {
    await clearPair();
    await app
      .get<Repository<User>>(getRepositoryToken(User), { strict: false })
      .delete({ phone: In([...Object.values(PHONES), DEV_PARTNER_PHONE]) });
    await app.close();
  });

  describe('the request', () => {
    it('only the person who sent "I can\'t make it today" can ask; the match shows the message only', async () => {
      // Nobody has said it yet.
      expect((await requestCallOff('max').expect(409)).body.code).toBe(
        'call_off_not_sender',
      );
      expect((await me('max')).date.canCallOff).toBe(false);

      await cantMakeIt('max').expect(201);
      expect((await me('max')).date.canCallOff).toBe(true);
      // C: the match's thread has the message only, no offer, and cannot ask.
      expect((await me('leonie')).date.canCallOff).toBe(false);
      expect((await me('leonie')).date.callOff ?? null).toBeNull();
      expect((await requestCallOff('leonie').expect(409)).body.code).toBe(
        'call_off_not_sender',
      );
      expect(await callOffRow()).toBeUndefined();
      expect(named('calloff_requested')).toHaveLength(0);
    });

    it('stores requester, time and deadline, shows B to the requester and D / E to the match, and fires calloff_requested once', async () => {
      await cantMakeIt().expect(201);
      const meet = (await dateRow()).scheduledAt;
      const res = await requestCallOff().expect(200);
      expect(res.body).toMatchObject({
        requestedByYou: true,
        status: 'open',
        deadline: meet.toISOString(),
      });
      expect(await callOffRow()).toMatchObject({
        requester_id: id.max,
        answer: null,
      });
      const mine = (await me('max')).date;
      expect(mine.callOff).toMatchObject({
        requestedByYou: true,
        status: 'open',
      });
      expect(mine.canCallOff).toBe(false);
      const theirs = (await me('leonie')).date;
      expect(theirs.callOff).toMatchObject({
        requestedByYou: false,
        status: 'open',
      });
      expect(theirs.callOff.answeredAt).toBeUndefined();
      expect(named('calloff_requested')).toHaveLength(1);
      expect(named('calloff_requested')[0]).toMatchObject({
        userId: id.max,
        properties: {
          date_id: dateId,
          minutes_before_start: expect.any(Number),
        },
      });
      // Never the message, a place or the other person.
      const sent = JSON.stringify(named('calloff_requested'));
      expect(sent).not.toContain(CANT_MAKE_IT);
      expect(sent).not.toContain(id.leonie);
    });

    it('one request per date, ever: a second is 409 call_off_exists, also after a decline', async () => {
      await requested();
      expect((await requestCallOff().expect(409)).body.code).toBe(
        'call_off_exists',
      );
      await answer('leonie', 'keep').expect(200);
      expect((await requestCallOff().expect(409)).body.code).toBe(
        'call_off_exists',
      );
      expect((await me('max')).date.canCallOff).toBe(false);
      expect(named('calloff_requested')).toHaveLength(1);
    });

    it('is refused from the meet time on, and an answer too', async () => {
      await cantMakeIt().expect(201);
      await moveMeetTo(-1);
      expect((await requestCallOff().expect(409)).body.code).toBe(
        'call_off_closed',
      );
      expect((await me('max')).date.canCallOff).toBe(false);
      expect(await callOffRow()).toBeUndefined();
      expect(named('calloff_requested')).toHaveLength(0);

      await requested();
      await moveMeetTo(-1);
      events = [];
      expect((await answer('leonie', 'agree').expect(409)).body.code).toBe(
        'call_off_expired',
      );
      // The refused answer runs the expiry for this date at once: the requester's cancel is already
      // there when Leonie re-reads, without waiting for the minute sweep.
      expect(await dateRow()).toMatchObject({
        status: DateStatus.Cancelled,
        cancelEntry: 'calloff_expired',
      });
      expect((await answer('leonie', 'keep').expect(409)).body.code).toBe(
        'date_not_active',
      );
      expect(named('calloff_answered')).toHaveLength(0);
      expect(named('date_cancelled')).toHaveLength(1);
    });

    it('a refused answer leaves the date alone when the requester came', async () => {
      await requested();
      await imHere('max');
      await moveMeetTo(-1);
      expect((await answer('leonie', 'agree').expect(409)).body.code).toBe(
        'call_off_expired',
      );
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
    });

    it('a stranger is 403 and the requester cannot answer their own request', async () => {
      await requested();
      await requestCallOff('anna').expect(403);
      expect((await answer('max', 'agree').expect(409)).body.code).toBe(
        'call_off_requester',
      );
      await answer('anna', 'agree').expect(403);
    });
  });

  describe('Agree', () => {
    it('in one go: called off, both I’m heres stored, chat closed, suggestions closed, match ended, +2 h skipped, events once', async () => {
      await requested();
      await imHere('max');
      await db.query(
        `INSERT INTO date_change_suggestions
           (date_id, sender_id, kind, value_time, was_time, entry, status, deadline, client_id)
         VALUES ($1, $2, 'time', now() + interval '4 hours', now() + interval '3 hours',
                 'chat_chip'::change_entry, 'pending'::change_status, now() + interval '1 hour', $3)`,
        [dateId, id.leonie, randomUUID()],
      );

      const res = await answer('leonie', 'agree', 'date_screen').expect(200);
      expect(res.body.callOff).toBeUndefined();
      expect(res.body.ended).toMatchObject({
        dateId,
        name: 'Max',
        reason: 'called_off',
        endedByYou: false,
        youWereHere: false,
      });
      expect((await dateRow()).status).toBe(DateStatus.CalledOff);
      expect(await callOffRow()).toMatchObject({
        answer: 'agree',
        answer_entry: 'date_screen',
        requester_checked_in: true,
        partner_checked_in: false,
      });
      // The chat is closed and no suggestion stays open.
      await say('leonie', undefined, 'Still there?').expect(409);
      const open = await db.query(
        `SELECT 1 FROM date_change_suggestions WHERE date_id = $1 AND status = 'pending'`,
        [dateId],
      );
      expect(open).toHaveLength(0);
      expect(await matchStatus()).toBe('cancelled');
      // The + 2 h close does not take it, even forced.
      await expect(
        app
          .get(DateTimeoutService)
          .closeOne(dateId, new Date(), { force: true }),
      ).resolves.toBe(false);
      expect((await dateRow()).status).toBe(DateStatus.CalledOff);

      expect(named('calloff_answered')).toHaveLength(1);
      expect(named('calloff_answered')[0]).toMatchObject({
        userId: id.leonie,
        properties: { answer: 'agree', entry: 'date_screen' },
      });
      expect(named('date_called_off')).toHaveLength(1);
      expect(named('date_called_off')[0].properties).toMatchObject({
        date_id: dateId,
        requester_checked_in: true,
        partner_checked_in: false,
      });
      expect(named('date_cancelled')).toHaveLength(0);
      expect(named('date_ended')).toHaveLength(0);
      expect(named('date_ended_in_chat')).toHaveLength(0);
      // A second Agree, or a Keep, finds it over: nothing more is written or fired.
      expect((await answer('leonie', 'agree').expect(409)).body.code).toBe(
        'date_not_active',
      );
      expect((await answer('leonie', 'keep').expect(409)).body.code).toBe(
        'date_not_active',
      );
      expect(named('date_called_off')).toHaveLength(1);
    });

    it('both people land on J, the one with an I’m here on K; the date counts for neither except that check', async () => {
      await requested();
      await imHere('max');
      await answer('leonie', 'agree').expect(200);
      for (const [who, name, here] of [
        ['max', 'Leonie', true],
        ['leonie', 'Max', false],
      ] as const) {
        const body = await me(who);
        expect(body.date).toBeNull();
        expect(body.ended).toMatchObject({
          dateId,
          name,
          endedByYou: false,
          reason: 'called_off',
          youWereHere: here,
        });
        expect(body.ended.matchAgain).toBeUndefined();
      }
      const record = app.get(ShowUpRecordService);
      // Max's I'm here stands as a confirmed counted date; Leonie gets nothing.
      expect(await record.recordFor(id.max)).toEqual({
        confirmed: 1,
        counted: 1,
      });
      expect(await record.recordFor(id.leonie)).toEqual({
        confirmed: 0,
        counted: 0,
      });
    });

    it('with nobody here the date counts for neither, and is no booked date for Reliability', async () => {
      await requested();
      await answer('leonie', 'agree').expect(200);
      const record = app.get(ShowUpRecordService);
      expect(await record.recordFor(id.max)).toEqual({
        confirmed: 0,
        counted: 0,
      });
      expect(await record.recordFor(id.leonie)).toEqual({
        confirmed: 0,
        counted: 0,
      });
      const probe: {
        pastDatesOf(
          ids: string[],
          now: Date,
        ): Promise<Map<string, { booked: number; attended: number }>>;
      } = app.get(SearchService);
      const past = await probe.pastDatesOf(
        [id.max, id.leonie],
        new Date(Date.now() + 3_600_000 * 5),
      );
      expect(past.get(id.max)?.booked ?? 0).toBe(0);
      expect(past.get(id.leonie)?.booked ?? 0).toBe(0);
    });
  });

  describe('Keep the date and Cancel my date on the card', () => {
    it('stores the answer and entry, shows F to the requester and I to the match, changes nothing else', async () => {
      await requested();
      await answer('leonie', 'keep', 'date_screen').expect(200);
      expect(await callOffRow()).toMatchObject({
        answer: 'keep',
        answer_entry: 'date_screen',
      });
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
      const mine = (await me('max')).date;
      expect(mine.callOff).toMatchObject({
        requestedByYou: true,
        status: 'kept',
        answeredAt: expect.any(String),
      });
      expect((await me('leonie')).date.callOff).toMatchObject({
        requestedByYou: false,
        status: 'kept',
      });
      // The offer never comes back, and a second answer is refused.
      expect(mine.canCallOff).toBe(false);
      expect((await answer('leonie', 'agree').expect(409)).body.code).toBe(
        'call_off_answered',
      );
      expect(named('calloff_answered')).toHaveLength(1);
      expect(named('calloff_answered')[0].properties).toMatchObject({
        answer: 'keep',
        entry: 'date_screen',
      });
      expect(named('date_called_off')).toHaveLength(0);
    });

    it('Cancel my date from the card is Date 07’s cancel with calloff_card; the match reads the chat message, not the body', async () => {
      await requested();
      await answer('leonie', 'keep').expect(200);
      events = [];
      const res = await cancel('max', {
        // Too short for a Date 07 message, and ignored: the server sends the chat's own text.
        message: 'short',
        entry: 'calloff_card',
      }).expect(200);
      expect(res.body).toMatchObject({
        endedByYou: true,
        reason: 'cancelled',
        cancelEntry: 'calloff_card',
      });
      expect(await dateRow()).toMatchObject({
        status: DateStatus.Cancelled,
        cancelledById: id.max,
        cancelEntry: 'calloff_card',
        cancelMessage: CANT_MAKE_IT,
      });
      expect((await me('leonie')).ended).toMatchObject({
        endedByYou: false,
        reason: 'cancelled',
        cancelMessage: CANT_MAKE_IT,
        cancelEntry: 'calloff_card',
      });
      expect((await me('max')).ended).not.toHaveProperty('cancelMessage');
      expect(named('date_cancelled')).toHaveLength(1);
      expect(named('date_cancelled')[0].properties).toMatchObject({
        entry: 'calloff_card',
      });
      expect(
        await db.query(`SELECT 1 FROM date_pair_blocks WHERE date_id = $1`, [
          dateId,
        ]),
      ).toHaveLength(1);
      const record = app.get(ShowUpRecordService);
      expect(await record.recordFor(id.max)).toEqual({
        confirmed: 0,
        counted: 1,
      });
      expect(await record.recordFor(id.leonie)).toEqual({
        confirmed: 0,
        counted: 0,
      });
    });

    it('calloff_card is refused before Keep, for anyone but the requester, and the red link stays gone', async () => {
      await requested();
      // Before Keep.
      expect(
        (
          await cancel('max', {
            message: CARD_CANCEL,
            entry: 'calloff_card',
          }).expect(409)
        ).body.code,
      ).toBe('cancel_link_gone');
      await answer('leonie', 'keep').expect(200);
      // The other person is not the requester.
      expect(
        (
          await cancel('leonie', {
            message: CARD_CANCEL,
            entry: 'calloff_card',
          }).expect(409)
        ).body.code,
      ).toBe('cancel_link_gone');
      // The red link is still gone for the requester; the server's own entry is never a client's.
      expect(
        (await cancel('max', { message: CARD_CANCEL }).expect(409)).body.code,
      ).toBe('cancel_link_gone');
      await cancel('max', {
        message: CARD_CANCEL,
        entry: 'calloff_expired',
      }).expect(400);
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
    });
  });

  describe('no answer by the meet time', () => {
    it('is the requester’s cancel: L for them, "had to cancel" with the message for the match; no calloff_answered', async () => {
      await requested();
      await imHere('leonie');
      await moveMeetTo(-1);
      events = [];
      await expect(app.get(CallOffService).expireDue(new Date())).resolves.toBe(
        1,
      );
      expect(await dateRow()).toMatchObject({
        status: DateStatus.Cancelled,
        cancelledById: id.max,
        cancelEntry: 'calloff_expired',
        cancelMessage: CANT_MAKE_IT,
        enderCheckedIn: false,
        partnerCheckedIn: true,
      });
      expect((await me('max')).ended).toMatchObject({
        dateId,
        name: 'Leonie',
        endedByYou: true,
        reason: 'cancelled',
        cancelEntry: 'calloff_expired',
      });
      expect((await me('max')).ended).not.toHaveProperty('cancelMessage');
      expect((await me('leonie')).ended).toMatchObject({
        endedByYou: false,
        reason: 'cancelled',
        cancelMessage: CANT_MAKE_IT,
        cancelEntry: 'calloff_expired',
        youWereHere: true,
      });
      expect(named('calloff_answered')).toHaveLength(0);
      expect(named('date_cancelled')).toHaveLength(1);
      expect(named('date_cancelled')[0].properties).toMatchObject({
        entry: 'calloff_expired',
        partner_checked_in: true,
      });
      const record = app.get(ShowUpRecordService);
      // 1 date not confirmed for Max; Leonie's I'm here stands as a confirmed counted date.
      expect(await record.recordFor(id.max)).toEqual({
        confirmed: 0,
        counted: 1,
      });
      expect(await record.recordFor(id.leonie)).toEqual({
        confirmed: 1,
        counted: 1,
      });
      expect(
        await db.query(`SELECT 1 FROM date_pair_blocks WHERE date_id = $1`, [
          dateId,
        ]),
      ).toHaveLength(1);
    });

    it('is idempotent and leaves alone an answered request, a request not yet due and a requester who is here', async () => {
      const sweep = () => app.get(CallOffService).expireDue(new Date());
      await requested();
      expect(await sweep()).toBe(0);
      await moveMeetTo(-1);
      await imHere('max');
      expect(await sweep()).toBe(0);
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);

      await requested();
      await answer('leonie', 'keep').expect(200);
      await moveMeetTo(-1);
      expect(await sweep()).toBe(0);

      await requested();
      await moveMeetTo(-1);
      expect(await sweep()).toBe(1);
      expect(await sweep()).toBe(0);
      expect(named('date_cancelled')).toHaveLength(1);
    });
  });

  describe('races end in one outcome only', () => {
    it('Agree against the expiry', async () => {
      await requested();
      events = [];
      // The sweep's clock is two hours on, so it is due while Agree (the real clock) still is not.
      const [agreed, expired] = await Promise.all([
        answer('leonie', 'agree'),
        app.get(CallOffService).expireDue(new Date(Date.now() + 2 * 3_600_000)),
      ]);
      const status = (await dateRow()).status;
      if (agreed.status === 200) {
        expect(expired).toBe(0);
        expect(status).toBe(DateStatus.CalledOff);
        expect(named('date_called_off')).toHaveLength(1);
        expect(named('date_cancelled')).toHaveLength(0);
      } else {
        expect(agreed.status).toBe(409);
        expect(expired).toBe(1);
        expect(status).toBe(DateStatus.Cancelled);
        expect(named('date_cancelled')).toHaveLength(1);
        expect(named('date_called_off')).toHaveLength(0);
      }
    });

    it('Agree against a cancel by the match', async () => {
      await requested();
      events = [];
      const [agreed, cancelled] = await Promise.all([
        answer('leonie', 'agree'),
        cancel('leonie', { message: CARD_CANCEL }),
      ]);
      expect([agreed.status, cancelled.status].sort()).toEqual([200, 409]);
      const loser = agreed.status === 409 ? agreed : cancelled;
      expect(loser.body.code).toBe('date_not_active');
      const status = (await dateRow()).status;
      expect(status).toBe(
        agreed.status === 200 ? DateStatus.CalledOff : DateStatus.Cancelled,
      );
      expect(
        named('date_called_off').length + named('date_cancelled').length,
      ).toBe(1);
    });
  });

  describe('Match again', () => {
    /** A fresh called-off date, then each person's taps. */
    const calledOff = async (
      a: 'yes' | 'no' | null,
      b: 'yes' | 'no' | null,
    ) => {
      await requested();
      await answer('leonie', 'agree').expect(200);
      if (a) await matchAgain('max', a).expect(204);
      if (b) await matchAgain('leonie', b).expect(204);
    };

    it('is a toggle until the person leaves, then final; fires once per person with the locked answer', async () => {
      await requested();
      expect((await matchAgain('max', 'yes').expect(409)).body.code).toBe(
        'date_not_called_off',
      );
      await answer('leonie', 'agree').expect(200);

      await matchAgain('max', 'yes').expect(204);
      await matchAgain('max', 'no').expect(204);
      await matchAgain('max', 'yes').expect(204);
      await matchAgain('leonie', 'no').expect(204);
      // Each person reads only their OWN answer, also after a restart.
      expect((await me('max')).ended.matchAgain).toBe('yes');
      expect((await me('leonie')).ended.matchAgain).toBe('no');
      expect(named('match_again_answered')).toHaveLength(0);

      await seen('max');
      expect(named('match_again_answered')).toHaveLength(1);
      expect(named('match_again_answered')[0]).toMatchObject({
        userId: id.max,
        properties: { date_id: dateId, answer: 'yes' },
      });
      expect((await matchAgain('max', 'no').expect(409)).body.code).toBe(
        'match_again_closed',
      );
      // Seen again: nothing more fires. The other person has not left yet and can still tap.
      await seen('max');
      expect(named('match_again_answered')).toHaveLength(1);
      await matchAgain('leonie', 'yes').expect(204);
      await seen('leonie');
      expect(named('match_again_answered')).toHaveLength(2);
      expect(named('match_again_answered')[1].properties).toMatchObject({
        answer: 'yes',
      });
      expect((await matchAgain('leonie', 'no').expect(409)).body.code).toBe(
        'match_again_closed',
      );
    });

    it('a person who gave no answer fires nothing', async () => {
      await calledOff(null, null);
      await seen('max');
      await seen('leonie');
      expect(named('match_again_answered')).toHaveLength(0);
    });

    it('is refused for a stranger', async () => {
      await calledOff(null, null);
      await matchAgain('anna', 'yes').expect(403);
    });

    it('neither person can read the other’s answer from any response', async () => {
      await calledOff('yes', 'no');
      const max = await me('max');
      const leonie = await me('leonie');
      // One "yes" (Max's own) and one "no" (Leonie's own): each outcome carries its owner's only.
      expect(max.ended.matchAgain).toBe('yes');
      expect(leonie.ended.matchAgain).toBe('no');
      const both = JSON.stringify([max.ended, leonie.ended]);
      expect(both.match(/"yes"/g)).toHaveLength(1);
      expect(both.match(/"no"/g)).toHaveLength(1);
    });

    it('only a mutual Yes lifts the Search block; Yes + No, No + No and no answer keep the pair apart, whatever the meet time', async () => {
      // The meet time is still ahead (60 minutes): the pair is hidden anyway.
      for (const [a, b, visible] of [
        [null, null, false],
        ['yes', 'no', false],
        ['no', 'yes', false],
        ['no', 'no', false],
        ['yes', null, false],
        ['yes', 'yes', true],
      ] as const) {
        await calledOff(a, b);
        expect(await pastPartners('max', 'leonie')).toEqual(
          visible ? [] : [id.leonie],
        );
        expect(await pastPartners('leonie', 'max')).toEqual(
          visible ? [] : [id.max],
        );
      }
    });

    it('reaches the real queue: hidden after Agree, back after Yes + Yes; Anna is found throughout', async () => {
      await calledOff(null, null);
      expect(await queueNames('max')).not.toContain('Leonie');
      expect(await queueNames('leonie')).not.toContain('Max');
      expect(await queueNames('max')).toContain('Anna');
      await matchAgain('max', 'yes').expect(204);
      expect(await queueNames('max')).not.toContain('Leonie');
      await matchAgain('leonie', 'yes').expect(204);
      expect(await queueNames('max')).toContain('Leonie');
      expect(await queueNames('leonie')).toContain('Max');
    });

    it('a mutual Yes also lifts the like that made the match', async () => {
      await calledOff(null, null);
      // The like a real match leaves behind: matched, never reopened.
      await db.query(
        `INSERT INTO "likes" ("sender_id", "receiver_id", "status") VALUES ($1, $2, 'matched')`,
        [id.max, id.leonie],
      );
      await matchAgain('max', 'yes').expect(204);
      expect(await queueNames('max')).not.toContain('Leonie');
      await matchAgain('leonie', 'yes').expect(204);
      expect(await queueNames('max')).toContain('Leonie');
      expect(await queueNames('leonie')).toContain('Max');
    });

    it('opens Search for both at once: the match ended with the date, so neither is held by it', async () => {
      await calledOff(null, null);
      expect(await matchStatus()).toBe('cancelled');
      expect((await me('max')).date).toBeNull();
      expect((await me('leonie')).date).toBeNull();
    });
  });
});

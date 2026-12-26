import { INestApplication, ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import request from 'supertest';
import { DataSource, In, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import { AnalyticsService } from './../src/modules/analytics/analytics.service';
import { DEV_PARTNER_PHONE } from './../src/modules/date-screen/date-dev.service';
import { DateEntity } from './../src/modules/dates/entities/date.entity';
import { DateStatus } from './../src/modules/dates/util/date-lifecycle';
import { NotificationDispatchService } from './../src/modules/notifications/services/notification-dispatch.service';
import { Profile } from './../src/modules/profiles/entities/profile.entity';
import { User } from './../src/modules/users/entities/user.entity';
import { pauseImHereReminders } from './pause-im-here-reminders';

/**
 * Date 06 (SHOWUP-197): end the date and "Stay for now", through the real app and database. The
 * pure rules are `date-end.spec.ts`, the service's mocked paths `date-end.service.spec.ts`.
 */
const PHONES = { you: '+491701970101', leonie: '+491701970102' };
const MINUTE = 60_000;

interface SentEvent {
  userId: string;
  eventName: string;
  properties?: Record<string, unknown>;
}

describe('Date 06 end and report (e2e)', () => {
  let app: INestApplication;
  let server: ReturnType<INestApplication['getHttpServer']>;
  let db: DataSource;
  let dates: Repository<DateEntity>;
  let config: ConfigService;
  const token: Record<string, string> = {};
  const id: Record<string, string> = {};
  let dateId: string;
  let events: SentEvent[];
  let pushes: Array<{ userId: string; type: string; params: unknown }>;

  const as = (who: string) => `Bearer ${token[who]}`;
  const named = (name: string) => events.filter((e) => e.eventName === name);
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
  const end = (who: string, reason: string, entry = 'end_date_bar') =>
    request(server)
      .post(`/dates/${dateId}/end`)
      .set('Authorization', as(who))
      .send({ reason, entry });
  const discomfort = (who: string) =>
    request(server)
      .post(`/dates/${dateId}/discomfort`)
      .set('Authorization', as(who));
  const me = (who: string) =>
    request(server).get('/me/date').set('Authorization', as(who)).expect(200);
  const seen = (who: string) =>
    request(server)
      .post(`/dates/${dateId}/ended/seen`)
      .set('Authorization', as(who))
      .expect(204);
  const dateRow = () => dates.findOneByOrFail({ id: dateId });
  /** A stored I'm here (Date 03, `date_im_here`): the person is confirmed, as "checked in" now reads. */
  const imHere = (who: string) =>
    db.query(
      `INSERT INTO date_im_here (date_id, user_id, method, location)
       VALUES ($1, $2, 'gps', ST_SetSRID(ST_MakePoint(13.42, 52.5), 4326)::geography)`,
      [dateId, id[who]],
    );
  /** A confirmed date whose agreed time is `minutes` from now (negative: already past). */
  const newDate = async (minutes: number) => {
    await dates
      .createQueryBuilder()
      .delete()
      .where('user_a_id IN (:...ids) OR user_b_id IN (:...ids)', {
        ids: [id.you, id.leonie],
      })
      .execute();
    await db.query(`DELETE FROM matches WHERE user_a_id = ANY($1::uuid[])`, [
      [id.you, id.leonie],
    ]);
    const [a, b] = [id.you, id.leonie].sort();
    await db.query(
      `INSERT INTO matches (user_a_id, user_b_id, status) VALUES ($1, $2, 'active')`,
      [a, b],
    );
    dateId = (
      await dates.save(
        dates.create({
          userAId: id.you,
          userBId: id.leonie,
          scheduledAt: new Date(Date.now() + minutes * MINUTE),
          status: DateStatus.Confirmed,
        }),
      )
    ).id;
  };
  const matchStatus = async () =>
    (
      await db.query<Array<{ status: string }>>(
        `SELECT status FROM matches WHERE user_a_id = ANY($1::uuid[])`,
        [[id.you, id.leonie]],
      )
    )[0].status;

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
    config = app.get(ConfigService);
    dates = app.get<Repository<DateEntity>>(getRepositoryToken(DateEntity), {
      strict: false,
    });
    const users = app.get<Repository<User>>(getRepositoryToken(User), {
      strict: false,
    });
    await users.delete({
      phone: In([...Object.values(PHONES), DEV_PARTNER_PHONE]),
    });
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
    jest
      .spyOn(app.get(AnalyticsService), 'trackServerEvent')
      .mockImplementation((p) => {
        events.push(p);
        return Promise.resolve();
      });
    jest
      .spyOn(app.get(NotificationDispatchService), 'sendPush')
      .mockImplementation((userId, type, params) => {
        pushes.push({ userId, type, params });
        return Promise.resolve({ status: 'sent', delivered: 1 });
      });
  });

  beforeEach(async () => {
    events = [];
    pushes = [];
    jest.spyOn(config, 'get').mockRestore();
    await newDate(-30);
  });

  afterAll(async () => {
    await dates
      .createQueryBuilder()
      .delete()
      .where('user_a_id IN (:...ids) OR user_b_id IN (:...ids)', {
        ids: [id.you, id.leonie],
      })
      .execute();
    await db.query(`DELETE FROM matches WHERE user_a_id = ANY($1::uuid[])`, [
      [id.you, id.leonie],
    ]);
    await app
      .get<Repository<User>>(getRepositoryToken(User), { strict: false })
      .delete({ phone: In([...Object.values(PHONES), DEV_PARTNER_PHONE]) });
    await app.close();
  });

  describe('the match is told', () => {
    it.each([
      ['met', () => imHere('you')],
      ['partner_no_show', () => imHere('you')],
      ['uncomfortable', () => imHere('you')],
    ])(
      'pushes date_partner_ended to her, never to you, after %s',
      async (reason, prepare) => {
        await prepare();
        await end('you', reason).expect(200);
        expect(pushes).toEqual([
          {
            userId: id.leonie,
            type: 'date_partner_ended',
            params: { name: 'Max' },
          },
        ]);
      },
    );

    it('pushes nothing for a refused end', async () => {
      await end('you', 'partner_no_show').expect(409);
      expect(pushes).toHaveLength(0);
    });
  });

  describe('We met needs your own I’m here', () => {
    it('is 409 not_checked_in without it, and stores nothing', async () => {
      const res = await end('you', 'met').expect(409);
      expect(res.body).toMatchObject({ code: 'not_checked_in' });
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
      expect(named('date_ended')).toHaveLength(0);
      expect(pushes).toHaveLength(0);
    });

    it('the match’s I’m here does not count for the ender', async () => {
      await imHere('leonie');
      await end('you', 'met').expect(409);
    });
  });

  describe('We met', () => {
    beforeEach(async () => {
      await imHere('you');
    });

    it('is 409 before_meet before the agreed time', async () => {
      await newDate(5);
      await imHere('you');
      const res = await end('you', 'met').expect(409);
      expect(res.body).toMatchObject({ code: 'before_meet' });
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
    });

    it('confirms the match when she never tapped, and her record shows it', async () => {
      await end('you', 'met').expect(200);
      const [row] = await db.query<
        Array<{ method: string; met: boolean; confirmed_by_id: string }>
      >(
        `SELECT method, met, confirmed_by_id FROM date_im_here WHERE date_id = $1 AND user_id = $2`,
        [dateId, id.leonie],
      );
      expect(row).toEqual({
        method: 'partner',
        met: false,
        confirmed_by_id: id.you,
      });
      expect(await dateRow()).toMatchObject({
        partnerCheckedIn: false,
        endMetConfirmed: false,
        endConfirmedPartner: true,
      });
    });

    it('ends once you are here, stores the evidence, closes the match and fires date_ended once', async () => {
      const res = await end('you', 'met', 'end_date_bar').expect(200);
      expect(res.body).toEqual({
        dateId,
        name: 'Leonie',
        endedByYou: true,
        reason: 'met',
      });
      const row = await dateRow();
      expect(row).toMatchObject({
        status: DateStatus.Ended,
        endedById: id.you,
        endReason: 'met',
        endEntry: 'end_date_bar',
        enderCheckedIn: true,
        partnerCheckedIn: false,
      });
      expect(row.endedAt).toBeInstanceOf(Date);
      expect(await matchStatus()).toBe('cancelled');
      expect(named('date_ended')).toHaveLength(1);
      expect(named('date_ended')[0]).toMatchObject({
        userId: id.you,
        properties: {
          date_id: dateId,
          end_reason: 'met',
          entry: 'end_date_bar',
          checked_in_count: 1,
          ender_checked_in: true,
          partner_checked_in: false,
          met_confirmed: false,
          minutes_vs_start: 30,
        },
      });
    });

    it('a second end, by either person, is 409 date_not_active and fires nothing more', async () => {
      await end('you', 'met').expect(200);
      for (const who of ['you', 'leonie']) {
        const res = await end(who, 'met').expect(409);
        expect(res.body).toMatchObject({ code: 'date_not_active' });
      }
      expect(named('date_ended')).toHaveLength(1);
    });

    it('two simultaneous ends: one 200, one 409, one event', async () => {
      await imHere('leonie');
      const [a, b] = await Promise.all([
        end('you', 'met'),
        end('leonie', 'met'),
      ]);
      expect([a.status, b.status].sort()).toEqual([200, 409]);
      expect(named('date_ended')).toHaveLength(1);
    });
  });

  describe('My date is not showing up', () => {
    it.each([30, -9])(
      'is 409 before_no_show_time %i minutes from the agreed time, even when checked in',
      async (minutes) => {
        await newDate(minutes);
        await imHere('you');
        const res = await end('you', 'partner_no_show', 'report').expect(409);
        expect(res.body).toMatchObject({
          statusCode: 409,
          code: 'before_no_show_time',
        });
        expect((await dateRow()).status).toBe(DateStatus.Confirmed);
        expect(named('date_ended')).toHaveLength(0);
      },
    );

    it('is 409 met_for_a_fact once the two met, however late', async () => {
      await imHere('you');
      await db.query(`UPDATE date_im_here SET met = true WHERE date_id = $1`, [
        dateId,
      ]);
      const res = await end('you', 'partner_no_show').expect(409);
      expect(res.body).toMatchObject({ code: 'met_for_a_fact' });
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
      expect(named('date_ended')).toHaveLength(0);
    });

    it('is 409 not_checked_in without your own I’m here', async () => {
      await imHere('leonie'); // the match's I'm here does not count for the ender
      const res = await end('you', 'partner_no_show').expect(409);
      expect(res.body).toMatchObject({ code: 'not_checked_in' });
      expect(named('date_ended')).toHaveLength(0);
    });

    it('ends from the agreed time once checked in, and the match who never tapped gets ended_not_confirmed (A)', async () => {
      await imHere('you');
      await end('you', 'partner_no_show', 'report').expect(200);
      expect(await dateRow()).toMatchObject({
        status: DateStatus.Ended,
        endReason: 'partner_no_show',
        endEntry: 'report',
        enderCheckedIn: true,
        partnerCheckedIn: false,
      });
      const body = (await me('leonie')).body;
      expect(body.ended).toMatchObject({
        reason: 'partner_no_show',
        partnerScreen: 'ended_not_confirmed',
        endedByYou: false,
        name: 'Max',
      });
    });

    it('gives the match who had tapped I’m here too ended_didnt_find (B)', async () => {
      await imHere('you');
      await imHere('leonie');
      await end('you', 'partner_no_show').expect(200);
      expect((await dateRow()).partnerCheckedIn).toBe(true);
      expect((await me('leonie')).body.ended).toMatchObject({
        partnerScreen: 'ended_didnt_find',
        metConfirmed: false,
      });
    });
  });

  describe('I do not feel comfortable', () => {
    it('is 409 not_checked_in without an I’m here, at any time', async () => {
      await newDate(60);
      const res = await end('you', 'uncomfortable', 'report').expect(409);
      expect(res.body).toMatchObject({ code: 'not_checked_in' });
    });

    it('ends when checked in, before the agreed time too', async () => {
      await newDate(60);
      await imHere('you');
      await end('you', 'uncomfortable', 'report').expect(200);
      expect((await dateRow()).endReason).toBe('uncomfortable');
      expect((await me('leonie')).body.ended).toMatchObject({
        reason: 'uncomfortable',
        partnerScreen: 'ended_uncomfortable',
      });
    });

    it('Head out now confirms the match and blocks the pair for good', async () => {
      await imHere('you');
      await end('you', 'uncomfortable', 'report').expect(200);
      const [{ n }] = await db.query<Array<{ n: number }>>(
        `SELECT count(*)::int AS n FROM date_im_here WHERE date_id = $1 AND user_id = $2 AND method = 'partner'`,
        [dateId, id.leonie],
      );
      expect(n).toBe(1);
      const [low, high] = [id.you, id.leonie].sort();
      const blocks = await db.query<Array<{ reason: string; date_id: string }>>(
        `SELECT reason, date_id FROM date_pair_blocks WHERE user_low = $1 AND user_high = $2`,
        [low, high],
      );
      expect(blocks).toEqual([{ reason: 'uncomfortable', date_id: dateId }]);
      expect((await dateRow()).endConfirmedPartner).toBe(true);
    });

    it('Stay for now is 409 not_checked_in before your own I’m here, and stores nothing', async () => {
      const res = await discomfort('you').expect(409);
      expect(res.body).toMatchObject({ code: 'not_checked_in' });
      const [{ n }] = await db.query<Array<{ n: number }>>(
        `SELECT count(*)::int AS n FROM date_discomfort_flags WHERE date_id = $1`,
        [dateId],
      );
      expect(n).toBe(0);
      expect(named('problem_stay_flagged')).toHaveLength(0);
    });

    it('Stay for now stores one flag per tap, fires each time and leaves the date on', async () => {
      await imHere('you');
      await discomfort('you').expect(204);
      await discomfort('you').expect(204);
      const [{ n }] = await db.query<Array<{ n: number }>>(
        `SELECT count(*)::int AS n FROM date_discomfort_flags WHERE date_id = $1 AND user_id = $2`,
        [dateId, id.you],
      );
      expect(n).toBe(2);
      expect(named('problem_stay_flagged')).toHaveLength(2);
      expect(named('problem_stay_flagged')[0].properties).toEqual({
        date_id: dateId,
        minutes_vs_start: 30,
      });
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
      expect((await me('you')).body.date).not.toBeNull();
    });

    it('Stay for now on an ended date is 409 date_not_active', async () => {
      await imHere('you');
      await end('you', 'met').expect(200);
      const res = await discomfort('you').expect(409);
      expect(res.body).toMatchObject({ code: 'date_not_active' });
    });
  });

  describe('Date 08: which screen the match sees (all six rows)', () => {
    /**
     * The match's I'm here, as a tap, a scan, or the ender's "{name} is here", stored before the end. A tap carries
     * its location: `CHK_date_im_here_gps_location` refuses a gps row without one.
     */
    const matchHere = (method: 'gps' | 'scan' | 'partner', met: boolean) =>
      db.query(
        `INSERT INTO date_im_here (date_id, user_id, method, met, confirmed_by_id, location)
         VALUES ($1, $2, $3, $4, $5, ST_GeogFromText($6))`,
        [
          dateId,
          id.leonie,
          method,
          met,
          method === 'partner' ? id.you : null,
          method === 'gps' ? 'SRID=4326;POINT(13.42 52.5)' : null,
        ],
      );
    const screenOf = async () => (await me('leonie')).body.ended;

    it('partner_no_show, the match never tapped: A, not confirmed', async () => {
      await imHere('you');
      await end('you', 'partner_no_show').expect(200);
      expect(await screenOf()).toMatchObject({
        partnerScreen: 'ended_not_confirmed',
      });
    });

    it('partner_no_show, the match had tapped: B', async () => {
      await imHere('you');
      await matchHere('gps', false);
      await end('you', 'partner_no_show').expect(200);
      expect(await screenOf()).toMatchObject({
        partnerScreen: 'ended_didnt_find',
      });
    });

    it('met, confirmed only by the ender’s "{name} is here": D, with metConfirmed', async () => {
      await imHere('you');
      await matchHere('partner', true);
      await end('you', 'met').expect(200);
      expect(await screenOf()).toMatchObject({
        partnerScreen: 'confirmed_you',
        metConfirmed: true,
      });
    });

    it('met for a fact by a scan: C with metConfirmed true', async () => {
      await imHere('you');
      await matchHere('scan', true);
      await end('you', 'met').expect(200);
      expect(await screenOf()).toMatchObject({
        partnerScreen: 'ended_met',
        metConfirmed: true,
      });
    });

    it('met, both by GPS: C with metConfirmed false', async () => {
      await imHere('you');
      await matchHere('gps', false);
      await end('you', 'met').expect(200);
      expect(await screenOf()).toMatchObject({
        partnerScreen: 'ended_met',
        metConfirmed: false,
      });
    });

    it('met, the match never tapped (the Yes inserts a partner row): C, not D', async () => {
      await imHere('you');
      await end('you', 'met').expect(200);
      expect(await screenOf()).toMatchObject({
        partnerScreen: 'ended_met',
        metConfirmed: false,
      });
    });

    /** "{name} is here", through the real endpoint: the caller confirms the other person (their own I'm here comes first). */
    const confirmPartner = (who: string) =>
      request(server)
        .post(`/dates/${dateId}/im-here/partner`)
        .set('Authorization', as(who))
        .expect(200);

    it('met, the match confirmed the ender with "{name} is here" first: C (the ender is the partner row), with metConfirmed', async () => {
      await imHere('leonie');
      await confirmPartner('leonie');
      await end('you', 'met').expect(200);
      expect(await screenOf()).toMatchObject({
        partnerScreen: 'ended_met',
        metConfirmed: true,
      });
    });

    it('the match as user_a: the ender confirms the match with "{name} is here", then ends met: D for user_a', async () => {
      // The date row has you as user_a and Leonie as user_b, so the match here is user_a.
      expect((await dateRow()).userAId).toBe(id.you);
      await imHere('leonie');
      await confirmPartner('leonie');
      await end('leonie', 'met').expect(200);
      expect((await me('you')).body.ended).toMatchObject({
        partnerScreen: 'confirmed_you',
        metConfirmed: true,
        endedByYou: false,
      });
    });

    it('uncomfortable, the match never tapped: E', async () => {
      await imHere('you');
      await end('you', 'uncomfortable', 'report').expect(200);
      expect(await screenOf()).toMatchObject({
        partnerScreen: 'ended_uncomfortable',
      });
    });
  });

  describe('the ended payload (R3)', () => {
    it('is reported to both people, each until they mark it seen', async () => {
      await imHere('you');
      await end('you', 'met').expect(200);
      const ender = (await me('you')).body;
      expect(ender.date).toBeNull();
      expect(ender.ended).toMatchObject({
        dateId,
        reason: 'met',
        endedByYou: true,
        name: 'Leonie',
      });
      expect(ender.ended.partnerScreen).toBeUndefined();
      const match = (await me('leonie')).body;
      expect(match.ended).toMatchObject({
        reason: 'met',
        endedByYou: false,
        partnerScreen: 'ended_met',
        metConfirmed: false,
      });

      await seen('you');
      expect((await me('you')).body.ended).toBeNull();
      expect((await me('leonie')).body.ended).not.toBeNull();
      await seen('leonie');
      expect((await me('leonie')).body.ended).toBeNull();
    });

    it('still reports a date ended in the chat as reason chat, with no partner screen', async () => {
      await db.query(
        `UPDATE dates SET status = 'ended_in_chat', ended_by_id = $2, ended_at = now() WHERE id = $1`,
        [dateId, id.you],
      );
      const body = (await me('leonie')).body;
      expect(body.ended).toMatchObject({ reason: 'chat', endedByYou: false });
      expect(body.ended.partnerScreen).toBeUndefined();
    });

    it('carries endsEnabled, and no cancel penalty (retired by SHOWUP-214), on the active date', async () => {
      const body = (await me('you')).body;
      expect(body.date.endsEnabled).toBe(true);
      expect(body.date).not.toHaveProperty('cancelPenaltyPoints');
    });

    it('frees both people: an ended date is not an active one', async () => {
      await imHere('you');
      await end('you', 'met').expect(200);
      expect((await me('you')).body.date).toBeNull();
      expect((await me('leonie')).body.date).toBeNull();
    });
  });

  describe('the DATE_ENDS_ENABLED switch (R1)', () => {
    const switchOff = () => {
      const real = config.get.bind(config);
      jest
        .spyOn(config, 'get')
        .mockImplementation((key: string, ...rest: unknown[]) =>
          key === 'DATE_ENDS_ENABLED'
            ? 'false'
            : (real as (k: string, ...r: unknown[]) => unknown)(key, ...rest),
        );
    };

    it('answers 404 on both routes, stores nothing, and reports endsEnabled false', async () => {
      switchOff();
      await end('you', 'met').expect(404);
      await discomfort('you').expect(404);
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
      expect(named('date_ended')).toHaveLength(0);
      const [{ n }] = await db.query<Array<{ n: number }>>(
        `SELECT count(*)::int AS n FROM date_discomfort_flags WHERE date_id = $1`,
        [dateId],
      );
      expect(n).toBe(0);
      expect((await me('you')).body.date.endsEnabled).toBe(false);
    });
  });

  it('refuses a stranger and a bad body', async () => {
    const stranger = '+491701970103';
    const start = await request(server)
      .post('/auth/phone/start')
      .send({ phone: stranger })
      .expect(200);
    const verify = await request(server)
      .post('/auth/phone/verify')
      .send({ phone: stranger, code: start.body.devCode })
      .expect(200);
    await request(server)
      .post(`/dates/${dateId}/end`)
      .set('Authorization', `Bearer ${verify.body.accessToken}`)
      .send({ reason: 'met', entry: 'end_date_bar' })
      .expect(403);
    await end('you', 'left_early').expect(400);
    // The system values are never a client's to post (SHOWUP-200).
    await end('you', 'timed_out').expect(400);
    await end('you', 'met', 'auto_switch').expect(400);
    // checkin_bar_link is retired (SHOWUP-213): old rows hold it, no client may send it.
    await end('you', 'met', 'checkin_bar_link').expect(400);
    await request(server)
      .post(`/dates/${dateId}/end`)
      .set('Authorization', as('you'))
      .send({ reason: 'met', entry: 'nowhere' })
      .expect(400);
    await app
      .get<Repository<User>>(getRepositoryToken(User), { strict: false })
      .delete({ phone: stranger });
  });
});

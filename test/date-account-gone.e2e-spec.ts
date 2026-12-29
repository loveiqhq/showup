import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import type { Server } from 'node:http';
import request from 'supertest';
import { DataSource } from 'typeorm';

import { AppModule } from './../src/app.module';
import { AnalyticsService } from './../src/modules/analytics/analytics.service';
import { AccountGoneService } from './../src/modules/dates/account-gone.service';
import { DateTimeoutService } from './../src/modules/dates/date-timeout.service';
import { DateEntity } from './../src/modules/dates/entities/date.entity';
import { ShowUpRecordService } from './../src/modules/dates/show-up-record.service';
import { DateStatus } from './../src/modules/dates/util/date-lifecycle';
import { NotificationDispatchService } from './../src/modules/notifications/services/notification-dispatch.service';
import { Profile } from './../src/modules/profiles/entities/profile.entity';
import { ModerationService } from './../src/modules/safety/moderation.service';
import { ModerationStanding } from './../src/modules/safety/util/safety';
import { pauseImHereReminders } from './pause-im-here-reminders';

/** Date 12 (SHOWUP-219): the other account is blocked or deleted during the date, through the real app and database. */
const PHONES = { you: '+491701990201', leonie: '+491701990202' };
type Who = keyof typeof PHONES;
const MINUTE = 60_000;

interface SentEvent {
  userId: string;
  eventName: string;
  properties?: Record<string, unknown>;
}

describe('Date 12 the other account is gone (e2e)', () => {
  let app: INestApplication;
  let server: Server;
  let db: DataSource;
  let moderation: ModerationService;
  let gone: AccountGoneService;
  let record: ShowUpRecordService;
  const token = {} as Record<Who, string>;
  const id = {} as Record<Who, string>;
  let dateId: string;
  let events: SentEvent[];
  let pushes: number;

  const as = (who: Who) => `Bearer ${token[who]}`;
  const ended = () => events.filter((e) => e.eventName === 'date_ended');
  const me = async (who: Who) =>
    (
      await request(server)
        .get('/me/date')
        .query({ tz: 'Etc/UTC' })
        .set('Authorization', as(who))
        .expect(200)
    ).body;
  const post = (who: Who, path: string, body: object = {}) =>
    request(server).post(path).set('Authorization', as(who)).send(body);
  const row = () =>
    db.getRepository(DateEntity).findOneByOrFail({ id: dateId });
  const ban = () =>
    moderation.setUserStanding(id.leonie, ModerationStanding.Banned, null);
  const imHere = (who: Who) =>
    db.query(
      `INSERT INTO date_im_here (date_id, user_id, method, location)
       VALUES ($1, $2, 'gps', ST_SetSRID(ST_MakePoint(13.42, 52.5), 4326)::geography)`,
      [dateId, id[who]],
    );
  const meetIn = (minutes: number) =>
    db
      .getRepository(DateEntity)
      .update(dateId, { scheduledAt: new Date(Date.now() + minutes * MINUTE) });

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({ whitelist: true, transform: true }),
    );
    await app.init();
    await pauseImHereReminders(app);
    server = app.getHttpServer();
    db = app.get(DataSource);
    moderation = app.get(ModerationService, { strict: false });
    gone = app.get(AccountGoneService, { strict: false });
    record = app.get(ShowUpRecordService, { strict: false });
    for (const [who, name] of [
      ['you', 'Max'],
      ['leonie', 'Leonie'],
    ] as const) {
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
      const profiles = db.getRepository(Profile);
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
      .mockImplementation(() => {
        pushes += 1;
        return Promise.resolve({ status: 'sent', delivered: 1 });
      });
  });

  beforeEach(async () => {
    events = [];
    pushes = 0;
    await db.query(`DELETE FROM dates`);
    await db.query(`DELETE FROM matches`);
    await db.query(
      `UPDATE users SET status = 'active', moderation_standing = 'active', deletion_requested_at = NULL
        WHERE id = ANY($1::uuid[])`,
      [[id.you, id.leonie]],
    );
    const [a, b] = [id.you, id.leonie].sort();
    await db.query(
      `INSERT INTO matches (user_a_id, user_b_id, status) VALUES ($1, $2, 'active')`,
      [a, b],
    );
    const dates = db.getRepository(DateEntity);
    dateId = (
      await dates.save(
        dates.create({
          userAId: a,
          userBId: b,
          scheduledAt: new Date(Date.now() + 60 * MINUTE),
          status: DateStatus.Confirmed,
        }),
      )
    ).id;
  });

  afterAll(async () => {
    await db.query(`DELETE FROM users WHERE id = ANY($1::uuid[])`, [
      [id.you, id.leonie],
    ]);
    await app.close();
  });

  it.each([
    { frame: 'A', meet: 60, here: false, endCase: 'gone_before_meet' },
    // Tapped inside meet − 10: still A, so the date counts for nobody ("This date doesn't count for you").
    { frame: 'A early', meet: 5, here: true, endCase: 'gone_before_meet' },
    { frame: 'B', meet: -5, here: true, endCase: 'gone_here' },
    { frame: 'C', meet: -5, here: false, endCase: 'gone_not_here' },
  ])(
    '$frame: blocking the account closes the date for the other person as $endCase',
    async ({ meet, here, endCase }) => {
      await meetIn(meet);
      if (here) await imHere('you');
      // The blocked account's own I'm here is stored, and never used for its record.
      await imHere('leonie');
      await db.query(
        `INSERT INTO date_change_suggestions (date_id, sender_id, kind, value_time, was_time, status, deadline, entry, client_id)
         VALUES ($1, $2, 'time', now() + interval '3 hours', now(), 'pending', now() + interval '1 hour', 'chat_chip', gen_random_uuid())`,
        [dateId, id.leonie],
      );
      await ban();

      const date = await row();
      expect(date).toMatchObject({
        status: DateStatus.Ended,
        endReason: 'account_gone',
        endEntry: 'account_closed',
        partnerCheckedIn: here,
      });
      expect(date.endedAt).toBeInstanceOf(Date);
      const body = await me('you');
      expect(body.date).toBeNull();
      expect(body.ended).toMatchObject({
        dateId,
        name: 'Leonie',
        endedByYou: false,
        reason: 'account_gone',
        partnerScreen: 'date_partner_account_gone',
        endCase,
        reviewPending: false,
      });
      expect(await record.recordFor(id.you)).toEqual({
        confirmed: endCase === 'gone_here' ? 1 : 0,
        counted: endCase === 'gone_here' ? 1 : 0,
      });
      expect(await record.recordFor(id.leonie)).toEqual({
        confirmed: 0,
        counted: 0,
      });
      const [left] = await db.query(
        `SELECT (SELECT count(*)::int FROM date_change_suggestions WHERE status = 'pending') AS pending,
                (SELECT count(*)::int FROM matches WHERE status = 'active') AS matches,
                (SELECT count(*)::int FROM date_pair_blocks) AS blocks`,
      );
      expect(left).toEqual({ pending: 0, matches: 0, blocks: 0 });

      expect(ended()).toHaveLength(1);
      expect(ended()[0].userId).toBe(id.you);
      expect(ended()[0].properties).toEqual({
        date_id: dateId,
        end_reason: 'account_gone',
        entry: 'account_closed',
        checked_in_count: here ? 2 : 1,
        partner_checked_in: here,
        met_confirmed: false,
        minutes_vs_start: expect.any(Number),
      });
      expect(JSON.stringify(ended()[0])).not.toContain(id.leonie);
      expect(pushes).toBe(0);
    },
  );

  it('is final: a second block, the sweeps and late actions change nothing', async () => {
    await meetIn(-125);
    await ban();
    const before = await row();
    await ban();
    await gone.closeOrphaned();
    await app
      .get(DateTimeoutService, { strict: false })
      .closeOne(dateId, new Date());
    expect((await row()).endedAt).toEqual(before.endedAt);
    expect((await row()).endReason).toBe('account_gone');
    expect(ended()).toHaveLength(1);
    await post('you', `/dates/${dateId}/end`, {
      reason: 'met',
      entry: 'end_date_bar',
    }).expect(409);
    await post('you', `/dates/${dateId}/cancel`, {
      message: 'Something came up and I am so sorry.',
    }).expect(409);
    await post('you', `/dates/${dateId}/chat`, { body: 'Hello?' }).expect(409);
  });

  it('an early I’m here does not count when the account goes before the meet time: the record says what screen A says', async () => {
    await meetIn(5);
    await imHere('you');
    await gone.closeDatesOf(id.leonie);
    expect(await record.recordFor(id.you)).toEqual({
      confirmed: 0,
      counted: 0,
    });
  });

  it('the +2 h switch never turns a gone account into a missed date', async () => {
    await meetIn(-121);
    await db.query(`UPDATE users SET status = 'deleted' WHERE id = $1`, [
      id.leonie,
    ]);
    const timeouts = app.get(DateTimeoutService, { strict: false });
    expect(await timeouts.closeOne(dateId, new Date())).toBe(false);
    expect(await gone.closeOrphaned()).toBe(1);
    expect(await record.recordFor(id.you)).toEqual({
      confirmed: 0,
      counted: 0,
    });
  });

  it('leaves a date that had already ended alone', async () => {
    await db
      .getRepository(DateEntity)
      .update(dateId, { status: DateStatus.Cancelled });
    await ban();
    expect((await row()).status).toBe(DateStatus.Cancelled);
    expect(ended()).toHaveLength(0);
  });

  it('limiting an account closes nothing', async () => {
    await moderation.setUserStanding(
      id.leonie,
      ModerationStanding.Limited,
      null,
    );
    await gone.closeOrphaned();
    expect((await row()).status).toBe(DateStatus.Confirmed);
  });

  it.each(['suspended', 'deleted', 'deletion_pending'])(
    'the sweep closes the date of an account support set to %s',
    async (status) => {
      await db.query(`UPDATE users SET status = $2 WHERE id = $1`, [
        id.leonie,
        status,
      ]);
      await gone.closeOrphaned();
      expect((await me('you')).ended.endCase).toBe('gone_before_meet');
      expect(ended()).toHaveLength(1);
    },
  );

  it('refuses to delete your own account while a date is on, and allows it after', async () => {
    const refused = await post('you', '/account/delete-request').expect(409);
    expect(refused.body).toMatchObject({ code: 'date_active', name: 'Leonie' });
    const [{ status }] = await db.query(
      `SELECT status FROM users WHERE id = $1`,
      [id.you],
    );
    expect(status).toBe('active');
    expect((await row()).status).toBe(DateStatus.Confirmed);
    expect(events).toEqual([]);

    await ban();
    await post('you', '/account/delete-request').expect(202);
  });
});

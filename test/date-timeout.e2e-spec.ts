import { INestApplication, ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { randomUUID } from 'crypto';
import type { Server } from 'node:http';
import request from 'supertest';
import { DataSource, In, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import { AnalyticsService } from './../src/modules/analytics/analytics.service';
import { DEV_PARTNER_PHONE } from './../src/modules/date-screen/date-dev.service';
import { DateTimeoutService } from './../src/modules/dates/date-timeout.service';
import type { ChangeSuggestionDto } from './../src/modules/dates/dto/change.dto';
import { DateEntity } from './../src/modules/dates/entities/date.entity';
import { DateStatus } from './../src/modules/dates/util/date-lifecycle';
import { NotificationDispatchService } from './../src/modules/notifications/services/notification-dispatch.service';
import { Profile } from './../src/modules/profiles/entities/profile.entity';
import { User } from './../src/modules/users/entities/user.entity';
import { pauseImHereReminders } from './pause-im-here-reminders';

/**
 * Date 09 (SHOWUP-200): the +2 h switch, through the real app and database. The pure rules are
 * `date-timeout.spec.ts`, the service's mocked paths `date-timeout.service.spec.ts`.
 *
 * The sweep uses a made-up `now` with a future meeting. The foreground tests backdate only
 * this pair's date and enable the switch for the duration of the HTTP reads.
 */
const PHONES = { you: '+491701990101', leonie: '+491701990102' };
const hourNow = new Date().getUTCHours();
const shift = 12 - hourNow;
const TZ =
  shift === 0
    ? 'Etc/GMT'
    : shift > 0
      ? `Etc/GMT-${shift}`
      : `Etc/GMT+${-shift}`;
const VENUE_NAME = 'E2E Timeout Cafe';
const BINDING_PLACE_ID = 'e2e:date-timeout';
const OTHER_PLACE_ID = 'fixture:bar-lenz';
const KRONE = { lat: 52.5028, lng: 13.4223 };
const MINUTE = 60_000;
const HOUR = 60 * MINUTE;

interface SentEvent {
  userId: string;
  eventName: string;
  properties?: Record<string, unknown>;
}

describe('Date 09 the +2 h switch (e2e)', () => {
  let app: INestApplication;
  let server: Server;
  let db: DataSource;
  let dates: Repository<DateEntity>;
  let config: ConfigService;
  let timeouts: DateTimeoutService;
  const token: Record<string, string> = {};
  const id: Record<string, string> = {};
  let venueId: string;
  let dateId: string;
  let meetAt: Date;
  let events: SentEvent[];
  let pushes: Array<{ userId: string; type: string }>;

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

  const withTimeoutSwitch = async <T>(
    flag: string | undefined,
    run: () => Promise<T>,
  ) => {
    const real = config.get.bind(config);
    const spy = jest
      .spyOn(config, 'get')
      .mockImplementation((key: string, ...rest: unknown[]) =>
        key === 'DATE_TIMEOUT_ENABLED'
          ? flag
          : (real as (k: string, ...r: unknown[]) => unknown)(key, ...rest),
      );
    try {
      return await run();
    } finally {
      spy.mockRestore();
    }
  };
  /** The switch is unset unless `flag` says otherwise. */
  const sweep = (now: Date, flag?: string) =>
    withTimeoutSwitch(flag, () => timeouts.closeDue(now));
  const due = () => new Date(meetAt.getTime() + 2 * HOUR);

  const me = (who: string) =>
    request(server)
      .get('/me/date')
      .query({ tz: TZ })
      .set('Authorization', as(who))
      .expect(200);
  const dateRow = () => dates.findOneByOrFail({ id: dateId });
  const matchStatus = async () =>
    (
      await db.query<Array<{ status: string }>>(
        `SELECT status FROM matches WHERE user_a_id = ANY($1::uuid[])`,
        [[id.you, id.leonie]],
      )
    )[0].status;
  /** The real I'm here tap at the meeting point (Date 03). */
  const tap = (who: string) =>
    request(server)
      .post(`/dates/${dateId}/im-here`)
      .set('Authorization', as(who))
      .send({
        latitude: KRONE.lat,
        longitude: KRONE.lng,
        entry: 'date_screen',
        clientTime: new Date().toISOString(),
        clientId: randomUUID(),
      });
  /** A stored I'm here (Date 03, `date_im_here`): the person is confirmed, as "checked in" now reads. */
  const imHere = (who: string) =>
    db.query(
      `INSERT INTO date_im_here (date_id, user_id, method, location)
       VALUES ($1, $2, 'gps', ST_SetSRID(ST_MakePoint(13.42, 52.5), 4326)::geography)`,
      [dateId, id[who]],
    );
  const end = (who: string) =>
    request(server)
      .post(`/dates/${dateId}/end`)
      .set('Authorization', as(who))
      .send({ reason: 'met', entry: 'end_date_bar' });
  const cancel = (who: string) =>
    request(server)
      .post(`/dates/${dateId}/cancel`)
      .set('Authorization', as(who))
      .send({ message: 'Something came up and I am so sorry.' });
  const discomfort = (who: string) =>
    request(server)
      .post(`/dates/${dateId}/discomfort`)
      .set('Authorization', as(who));
  const suggest = (who: string, body: Record<string, unknown>) =>
    request(server)
      .post(`/dates/${dateId}/suggestions`)
      .set('Authorization', as(who))
      .send({
        entry: 'chat_chip',
        clientId: randomUUID(),
        tz: TZ,
        ...body,
      });
  const agree = (who: string, sid: string) =>
    request(server)
      .post(`/dates/${dateId}/suggestions/${sid}/agree`)
      .set('Authorization', as(who))
      .send({ surface: 'coordinate_card' });
  const slotsFor = async (who: string): Promise<string[]> =>
    (await me(who)).body.date.change.slots;

  const addWindow = async (userId: string, from: Date, to: Date) => {
    const [w] = await db.query<Array<{ id: string }>>(
      `INSERT INTO check_in_windows (user_id, committed_at, closes_at, motivation, vibes)
       VALUES ($1, now(), $2, 'long_term', ARRAY['coffee_chat']::check_in_vibe_enum[]) RETURNING id`,
      [userId, new Date(Date.now() + 48 * HOUR)],
    );
    await db.query(
      `INSERT INTO check_ins (user_id, availability_start, availability_end, check_in_window_id)
       VALUES ($1, $2, $3, $4)`,
      [userId, from, to, w.id],
    );
  };
  const wipe = async () => {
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
    // The live reminder sweep would push mid-assertion (SHOWUP-211 review I-1).
    await pauseImHereReminders(app);
    server = app.getHttpServer();
    db = app.get(DataSource);
    config = app.get(ConfigService);
    timeouts = app.get(DateTimeoutService);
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
    // Both people are free from an hour ago to ten hours ahead (so a later time can be agreed).
    for (const who of ['you', 'leonie'] as const) {
      await addWindow(
        id[who],
        new Date(Date.now() - HOUR),
        new Date(Date.now() + 10 * HOUR),
      );
    }
    await db.query(`DELETE FROM venues WHERE place_id IN ($1, $2)`, [
      BINDING_PLACE_ID,
      OTHER_PLACE_ID,
    ]);
    const [venue] = await db.query<Array<{ id: string }>>(
      `INSERT INTO venues (name, address, location, place_id, place_type)
       VALUES ($1, 'Manteuffelstr. 30, Kreuzberg',
               ST_SetSRID(ST_MakePoint($2, $3), 4326)::geography, $4, 'cafe') RETURNING id`,
      [VENUE_NAME, KRONE.lng, KRONE.lat, BINDING_PLACE_ID],
    );
    venueId = venue.id;

    jest
      .spyOn(app.get(AnalyticsService), 'trackServerEvent')
      .mockImplementation((p) => {
        events.push(p);
        return Promise.resolve();
      });
    jest
      .spyOn(app.get(NotificationDispatchService), 'sendPush')
      .mockImplementation((userId, type) => {
        pushes.push({ userId, type });
        return Promise.resolve({ status: 'sent', delivered: 1 });
      });
  });

  beforeEach(async () => {
    events = [];
    pushes = [];
    await wipe();
    const [a, b] = [id.you, id.leonie].sort();
    await db.query(
      `INSERT INTO matches (user_a_id, user_b_id, status) VALUES ($1, $2, 'active')`,
      [a, b],
    );
    meetAt = new Date(Date.now() + 60 * MINUTE);
    dateId = (
      await dates.save(
        dates.create({
          userAId: id.you,
          userBId: id.leonie,
          scheduledAt: meetAt,
          venueId,
          status: DateStatus.Confirmed,
        }),
      )
    ).id;
  });

  afterAll(async () => {
    await wipe();
    await app
      .get<Repository<User>>(getRepositoryToken(User), { strict: false })
      .delete({ phone: In([...Object.values(PHONES), DEV_PARTNER_PHONE]) });
    await db.query(`DELETE FROM venues WHERE place_id IN ($1, $2)`, [
      BINDING_PLACE_ID,
      OTHER_PLACE_ID,
    ]);
    await app.close();
  });

  describe('closing a date at +2 h', () => {
    it('replaces the closed arrival card on the first read, even before the sweep', async () => {
      await imHere('leonie');
      await dates.update(dateId, {
        scheduledAt: new Date(Date.now() - 2 * HOUR),
      });
      await withTimeoutSwitch('true', async () => {
        const replies = await Promise.all([me('you'), me('leonie')]);
        for (const { body } of replies) {
          expect(body.date).toBeNull();
          expect(body.ended).toMatchObject({
            dateId,
            reason: 'timed_out',
            partnerScreen: 'date_timed_out',
          });
        }
      });
      expect((await dateRow()).status).toBe(DateStatus.TimedOut);
      expect(named('date_ended')).toHaveLength(1);
      expect(named('date_ended')[0].properties?.checked_in_count).toBe(1);
    });

    it('keeps the date active before +2 h or while Date 09 is disabled', async () => {
      await dates.update(dateId, {
        scheduledAt: new Date(Date.now() - 2 * HOUR + MINUTE),
      });
      await withTimeoutSwitch('true', async () => {
        expect((await me('you')).body.date.id).toBe(dateId);
      });
      await dates.update(dateId, {
        scheduledAt: new Date(Date.now() - 2 * HOUR),
      });
      await withTimeoutSwitch('false', async () => {
        expect((await me('you')).body.date.id).toBe(dateId);
      });
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
      expect(named('date_ended')).toHaveLength(0);
    });

    it('still answers the read when the close on read fails, and leaves the date to the sweep', async () => {
      await dates.update(dateId, {
        scheduledAt: new Date(Date.now() - 2 * HOUR),
      });
      // A lock timeout inside the close's transaction, once.
      const close = jest
        .spyOn(timeouts, 'closeOne')
        .mockRejectedValueOnce(new Error('lock timeout'));
      try {
        await withTimeoutSwitch('true', async () => {
          expect((await me('you')).body.date.id).toBe(dateId);
        });
        expect(close).toHaveBeenCalledTimes(1);
      } finally {
        close.mockRestore();
      }
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
      expect(named('date_ended')).toHaveLength(0);
    });

    // The two sides of one date: `you` tapped alone is C on one phone and D on the other.
    it.each([
      { count: 0, met: false, you: 'none', leonie: 'none' },
      { count: 1, met: false, you: 'you', leonie: 'other' },
      { count: 2, met: false, you: 'both', leonie: 'both' },
      { count: 2, met: true, you: 'met', leonie: 'met' },
    ])(
      'closes it with $count stored I’m here(s), met $met: case $you / $leonie, and fires date_ended once',
      async ({ count, met, ...cases }) => {
        if (count >= 1) await imHere('you');
        if (count >= 2) await imHere('leonie');
        if (met) {
          await db.query(
            `UPDATE date_im_here SET met = true WHERE date_id = $1`,
            [dateId],
          );
        }

        await expect(sweep(due())).resolves.toBe(1);

        const row = await dateRow();
        expect(row.status).toBe(DateStatus.TimedOut);
        expect(row.endedById).toBeNull();
        expect(row.endReason).toBe('timed_out');
        expect(row.endEntry).toBe('auto_switch');
        expect(row.endedAt).toBeInstanceOf(Date);
        expect(await matchStatus()).toBe('cancelled');
        const [{ n }] = await db.query<Array<{ n: number }>>(
          `SELECT count(*)::int AS n FROM date_status_changes
            WHERE date_id = $1 AND to_status = 'timed_out'`,
          [dateId],
        );
        expect(n).toBe(1);

        expect(named('date_ended')).toHaveLength(1);
        expect(named('date_ended')[0]).toMatchObject({
          userId: id.you,
          properties: {
            date_id: dateId,
            end_reason: 'timed_out',
            entry: 'auto_switch',
            checked_in_count: count,
            met_confirmed: met,
            minutes_vs_start: 120,
          },
        });
        expect(named('date_ended')[0].properties).not.toHaveProperty(
          'ender_checked_in',
        );
        expect(named('date_ended')[0].properties).not.toHaveProperty(
          'partner_checked_in',
        );
        expect(pushes).toEqual([]);
        expect(row.endMetConfirmed).toBe(met);

        for (const who of ['you', 'leonie'] as const) {
          const { ended } = (await me(who)).body;
          expect(ended).toMatchObject({
            dateId,
            reason: 'timed_out',
            endedByYou: false,
            partnerScreen: 'date_timed_out',
            endCase: cases[who],
            reviewPending: ['met', 'both', 'you'].includes(cases[who]),
          });
        }
      },
    );

    it('closes it with an open discomfort flag too', async () => {
      // Stay for now needs your own I’m here (L is only reached after it).
      await imHere('you');
      await discomfort('you').expect(204);
      await expect(sweep(due())).resolves.toBe(1);
      expect((await dateRow()).status).toBe(DateStatus.TimedOut);
      expect(named('date_ended')).toHaveLength(1);
    });

    it('does not close it at +2 h minus a minute', async () => {
      await expect(sweep(new Date(due().getTime() - MINUTE))).resolves.toBe(0);
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
      expect(named('date_ended')).toHaveLength(0);
    });

    it('closes once when the sweep runs twice, with one date_ended', async () => {
      await expect(sweep(due())).resolves.toBe(1);
      await expect(sweep(due())).resolves.toBe(0);
      expect(named('date_ended')).toHaveLength(1);
    });

    it('closes nothing while the switch is false', async () => {
      for (const flag of ['false', 'FALSE']) {
        await expect(sweep(due(), flag)).resolves.toBe(0);
      }
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
      expect(named('date_ended')).toHaveLength(0);
    });
  });

  describe('the due time follows the latest agreed meet time', () => {
    it('after an agreed later time the old due time closes nothing and the new one does', async () => {
      const [, slot] = await slotsFor('you');
      const time: ChangeSuggestionDto = (
        await suggest('you', { kind: 'time', time: slot }).expect(201)
      ).body;
      await agree('leonie', time.id).expect(200);
      const later = new Date(slot);
      expect((await dateRow()).scheduledAt.toISOString()).toBe(
        later.toISOString(),
      );

      await expect(sweep(due())).resolves.toBe(0);
      expect((await dateRow()).status).toBe(DateStatus.Confirmed);
      await expect(sweep(new Date(later.getTime() + 2 * HOUR))).resolves.toBe(
        1,
      );
      expect((await dateRow()).status).toBe(DateStatus.TimedOut);
      expect(named('date_ended')[0].properties?.minutes_vs_start).toBe(120);
    });

    it('a pending time suggestion and an agreed place change leave the due time alone', async () => {
      const [, slot] = await slotsFor('you');
      await suggest('you', { kind: 'time', time: slot }).expect(201);
      const place: ChangeSuggestionDto = (
        await suggest('you', {
          kind: 'place',
          placeId: OTHER_PLACE_ID,
          fromSearch: false,
        }).expect(201)
      ).body;
      await agree('leonie', place.id).expect(200);

      expect((await dateRow()).scheduledAt.toISOString()).toBe(
        meetAt.toISOString(),
      );
      await expect(sweep(new Date(due().getTime() - MINUTE))).resolves.toBe(0);
      await expect(sweep(due())).resolves.toBe(1);
    });
  });

  describe('a date that is already over is untouched', () => {
    it.each([
      [DateStatus.Ended],
      [DateStatus.Cancelled],
      [DateStatus.EndedInChat],
    ])('%s', async (status) => {
      await dates.update({ id: dateId }, { status });
      await expect(sweep(due())).resolves.toBe(0);
      expect((await dateRow()).status).toBe(status);
      expect(named('date_ended')).toHaveLength(0);
      expect(await matchStatus()).toBe('active');
    });
  });

  it('D keeps the case it closed with after the other person’s later Yes, and sees nothing new', async () => {
    await imHere('you');
    await sweep(due());
    await request(server)
      .post(`/dates/${dateId}/ended/seen`)
      .set('Authorization', as('leonie'))
      .expect(204);
    // What flow 10's submit will write: the confirmation of the person who never tapped.
    await imHere('leonie');
    const row = await dateRow();
    expect(row.userAId === id.leonie ? row.aEndCase : row.bEndCase).toBe(
      'other',
    );
    expect((await me('leonie')).body.ended).toBeNull();
  });

  describe('after the switch', () => {
    beforeEach(async () => {
      await sweep(due());
      events = [];
    });

    it('a Date 06 end answers 409 date_not_active and stores nothing', async () => {
      const res = await end('you').expect(409);
      expect(res.body).toMatchObject({ code: 'date_not_active' });
      const row = await dateRow();
      expect(row.status).toBe(DateStatus.TimedOut);
      expect(row.endedById).toBeNull();
      expect(row.endReason).toBe('timed_out');
      expect(named('date_ended')).toHaveLength(0);
      expect(pushes).toEqual([]);
    });

    it('a Date 07 cancel answers 409 date_not_active and stores nothing', async () => {
      const res = await cancel('you').expect(409);
      expect(res.body).toMatchObject({ code: 'date_not_active' });
      const row = await dateRow();
      expect(row.status).toBe(DateStatus.TimedOut);
      expect(row.cancelledById).toBeNull();
      expect(named('date_cancelled')).toHaveLength(0);
    });

    it('an I’m here answers 409 not_active and stores nothing', async () => {
      const made = await tap('you').expect(409);
      expect(made.body).toMatchObject({ code: 'not_active' });
      const rows = await db.query<Array<{ n: number }>>(
        `SELECT count(*)::int AS n FROM date_im_here WHERE date_id = $1`,
        [dateId],
      );
      expect(rows[0].n).toBe(0);
    });
  });

  describe('the dev time-out button', () => {
    beforeEach(async () => {
      // The dev date is with the test match, so the beforeEach's date with Leonie goes first.
      await wipe();
      await request(server)
        .post('/dev/date')
        .set('Authorization', as('you'))
        .send({ minutesFromNow: 60 })
        .expect(204);
    });

    it('closes the test date at once, switch unset and not due, through the real close', async () => {
      await request(server)
        .post('/dev/date/time-out')
        .set('Authorization', as('you'))
        .expect(204);
      const { ended } = (await me('you')).body;
      expect(ended).toMatchObject({
        reason: 'timed_out',
        endedByYou: false,
        partnerScreen: 'date_timed_out',
      });
      expect(named('date_ended')).toHaveLength(1);
      expect(named('date_ended')[0].properties).toMatchObject({
        end_reason: 'timed_out',
        entry: 'auto_switch',
      });
      // A second press has no active date to close.
      await request(server)
        .post('/dev/date/time-out')
        .set('Authorization', as('you'))
        .expect(404);
    });

    it('is refused in production, as the other dev routes are, and closes nothing', async () => {
      const real = config.get.bind(config);
      const spy = jest
        .spyOn(config, 'get')
        .mockImplementation((key: string, ...rest: unknown[]) =>
          key === 'app.env'
            ? 'production'
            : (real as (k: string, ...r: unknown[]) => unknown)(key, ...rest),
        );
      try {
        await request(server)
          .post('/dev/date/time-out')
          .set('Authorization', as('you'))
          .expect(404);
      } finally {
        spy.mockRestore();
      }
      expect(named('date_ended')).toHaveLength(0);
      expect((await me('you')).body.date).toBeTruthy();
    });
  });

  it('an I’m here stored while the date is confirmed tells her, and is counted by the switch', async () => {
    // Meet in 5 minutes: the I'm here window (meet − 10 … + 30) is open now.
    meetAt = new Date(Date.now() + 5 * MINUTE);
    await dates.update({ id: dateId }, { scheduledAt: meetAt });
    await tap('you').expect(200);
    expect(pushes).toEqual([{ userId: id.leonie, type: 'date_partner_here' }]);

    await expect(sweep(due())).resolves.toBe(1);
    expect(named('date_ended')[0].properties?.checked_in_count).toBe(1);
    // The stored fact outlives the close: nothing removes it.
    const rows = await db.query<Array<{ user_id: string }>>(
      `SELECT user_id FROM date_im_here WHERE date_id = $1`,
      [dateId],
    );
    expect(rows.map((r) => r.user_id)).toEqual([id.you]);
  });
});

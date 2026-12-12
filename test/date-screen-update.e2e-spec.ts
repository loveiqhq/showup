import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { randomUUID } from 'crypto';
import request from 'supertest';
import { DataSource, In, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import { CheckInWindow } from './../src/modules/check-ins/entities/check-in-window.entity';
import { CheckInsService } from './../src/modules/check-ins/check-ins.service';
import { ChangeSuggestionsService } from './../src/modules/dates/change-suggestions.service';
import { DateEntity } from './../src/modules/dates/entities/date.entity';
import { DateStatus } from './../src/modules/dates/util/date-lifecycle';
import { Profile } from './../src/modules/profiles/entities/profile.entity';
import { User } from './../src/modules/users/entities/user.entity';
import { pauseImHereReminders } from './pause-im-here-reminders';

/**
 * What the Date screen's update (SHOWUP-212) adds to `GET /me/date`, through the real app against a
 * real database: the other person's show-up record, Cancel my date's gone-for-good state, and the
 * Change meet time pill's gate. The pure rules are `show-up-record.spec.ts`, `cancel-link.spec.ts`
 * and `active-date.spec.ts`.
 */
const PHONES = {
  you: '+491701990201',
  leonie: '+491701990202',
};
const BRANDENBURG_GATE = { lat: 52.5163, lng: 13.3777 };
const REICHSTAG = { lat: 52.5186, lng: 13.3761 };
const TZ = 'Europe/Berlin';

describe('The Date screen update (e2e)', () => {
  let app: INestApplication;
  let server: ReturnType<INestApplication['getHttpServer']>;
  let db: DataSource;
  let dates: Repository<DateEntity>;
  const token: Record<string, string> = {};
  const id: Record<string, string> = {};

  const as = (who: string) => `Bearer ${token[who]}`;
  const minutesFromNow = (m: number) => new Date(Date.now() + m * 60_000);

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

  const screen = async (who = 'you') =>
    (
      await request(server)
        .get('/me/date')
        .query({ tz: TZ })
        .set('Authorization', as(who))
        .expect(200)
    ).body.date;

  const makeDate = async (meetInMinutes: number) =>
    (
      await dates.save(
        dates.create({
          userAId: id.you,
          userBId: id.leonie,
          scheduledAt: minutesFromNow(meetInMinutes),
          status: DateStatus.Confirmed,
        }),
      )
    ).id;

  /** A real time suggestion, on the first slot the payload offers the sender. */
  const suggestTime = async (who: string, dateId: string) => {
    const slots: string[] = (await screen(who)).change.slots;
    expect(slots.length).toBeGreaterThan(0);
    return request(server)
      .post(`/dates/${dateId}/suggestions`)
      .set('Authorization', as(who))
      .send({
        kind: 'time',
        time: slots[0],
        entry: 'coordinate_card',
        clientId: randomUUID(),
        tz: TZ,
      })
      .expect(201);
  };

  const say = (who: string, dateId: string, body: Record<string, unknown>) =>
    request(server)
      .post(`/dates/${dateId}/chat`)
      .set('Authorization', as(who))
      .send({ clientId: randomUUID(), ...body });

  const imHereRow = (dateId: string, userId: string) =>
    db.query(
      `INSERT INTO date_im_here (date_id, user_id, method) VALUES ($1, $2, 'gps')`,
      [dateId, userId],
    );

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
    dates = app.get<Repository<DateEntity>>(getRepositoryToken(DateEntity), {
      strict: false,
    });
    const users = app.get<Repository<User>>(getRepositoryToken(User), {
      strict: false,
    });
    await users.delete({ phone: In(Object.values(PHONES)) });
    await signIn('you');
    await signIn('leonie');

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
    const windows = db.getRepository(CheckInWindow);
    for (const who of ['you', 'leonie']) {
      await windows.save(
        windows.create({
          userId: id[who],
          closesAt: minutesFromNow(48 * 60),
          committedAt: new Date(),
          motivation: 'long_term',
          vibes: ['coffee_chat'],
          district: 'Mitte',
        }),
      );
    }
    const checkIns = app.get(CheckInsService);
    const span = {
      availabilityStart: minutesFromNow(1).toISOString(),
      availabilityEnd: minutesFromNow(300).toISOString(),
      preparationMinutes: 20,
    };
    await checkIns.create(id.you, {
      ...span,
      latitude: BRANDENBURG_GATE.lat,
      longitude: BRANDENBURG_GATE.lng,
    });
    await checkIns.create(id.leonie, {
      ...span,
      latitude: REICHSTAG.lat,
      longitude: REICHSTAG.lng,
    });
  });

  beforeEach(async () => {
    await dates
      .createQueryBuilder()
      .delete()
      .where('user_a_id IN (:...ids) OR user_b_id IN (:...ids)', {
        ids: Object.values(id),
      })
      .execute();
  });

  afterAll(async () => {
    await app
      .get<Repository<User>>(getRepositoryToken(User), { strict: false })
      .delete({ phone: In(Object.values(PHONES)) });
    await app.close();
  });

  describe('Cancel my date link (R7)', () => {
    it('is there until the viewer suggests a time, then gone for good: agreed or expired changes nothing', async () => {
      const dateId = await makeDate(100);
      const before = await screen();
      expect(before.cancelLinkGone).toBe(false);
      expect(before.cancelLinkGoneCause).toBeNull();

      const created = await suggestTime('you', dateId);
      const after = await screen();
      expect(after.cancelLinkGone).toBe(true);
      expect(after.cancelLinkGoneCause).toBe('suggested_time');

      await request(server)
        .post(`/dates/${dateId}/suggestions/${created.body.id}/agree`)
        .set('Authorization', as('leonie'))
        .send({ surface: 'coordinate_card' })
        .expect(201);
      expect((await screen()).cancelLinkGoneCause).toBe('suggested_time');

      // A second suggestion, left to expire.
      await suggestTime('you', dateId);
      await db.query(
        `UPDATE date_change_suggestions SET deadline = now() WHERE date_id = $1 AND status = 'pending'`,
        [dateId],
      );
      await app.get(ChangeSuggestionsService).expireDue(new Date());
      expect((await screen()).cancelLinkGone).toBe(true);
    });

    it('is not touched by the other person’s own suggestion', async () => {
      const dateId = await makeDate(100);
      await suggestTime('leonie', dateId);
      const mine = await screen('you');
      expect(mine.cancelLinkGone).toBe(false);
      expect(mine.cancelLinkGoneCause).toBeNull();
      expect((await screen('leonie')).cancelLinkGoneCause).toBe(
        'suggested_time',
      );
    });

    it('goes with an "I can’t make it today" message, not with a plain one', async () => {
      const dateId = await makeDate(60);
      await say('you', dateId, {
        reason: 'running_late',
        body: 'Running late',
      }).expect(201);
      expect((await screen()).cancelLinkGone).toBe(false);

      await say('you', dateId, {
        reason: 'cant_make_it',
        body: 'I can’t make it today',
      }).expect(201);
      const after = await screen();
      expect(after.cancelLinkGone).toBe(true);
      expect(after.cancelLinkGoneCause).toBe('cant_make_it');
    });
  });

  describe('match.showUp (R10)', () => {
    it('is New with no counted date', async () => {
      await makeDate(100);
      expect((await screen()).match.showUp).toEqual({
        confirmed: 0,
        counted: 0,
      });
    });

    it('counts the other person’s finished date they were confirmed at', async () => {
      await makeDate(100);
      const [past] = await db.query<Array<{ id: string }>>(
        `INSERT INTO dates (user_a_id, user_b_id, scheduled_at, status)
         VALUES ($1, $2, $3, 'ended') RETURNING id`,
        [id.you, id.leonie, minutesFromNow(-3 * 24 * 60)],
      );
      await imHereRow(past.id, id.leonie);
      const body = await screen();
      expect(body.match.showUp).toEqual({ confirmed: 1, counted: 1 });
    });
  });

  describe('changeAllowed (R3, R11)', () => {
    it('is true well before meet - 0:45 and false once an I’m here is stored', async () => {
      const dateId = await makeDate(100);
      expect((await screen()).changeAllowed).toBe(true);
      await imHereRow(dateId, id.leonie);
      const after = await screen();
      expect(after.changeAllowed).toBe(false);
      expect(after.change.allowed).toBe(false);
    });
  });
});

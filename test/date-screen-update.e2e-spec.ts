import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { randomUUID } from 'crypto';
import type { Server } from 'node:http';
import request from 'supertest';
import { DataSource, In, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import type { ActiveDateDto } from './../src/modules/date-screen/dto/active-date.dto';
import { ChangeSuggestionsService } from './../src/modules/dates/change-suggestions.service';
import { NotificationDispatchService } from './../src/modules/notifications/services/notification-dispatch.service';
import { AnalyticsService } from './../src/modules/analytics/analytics.service';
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
// Local noon, so "before local midnight" never empties the slot list whatever time CI runs (as change.e2e-spec.ts).
const shift = 12 - new Date().getUTCHours();
const TZ =
  shift === 0
    ? 'Etc/GMT'
    : shift > 0
      ? `Etc/GMT-${shift}`
      : `Etc/GMT+${-shift}`;
const MINUTE = 60_000;
const VENUE_NAME = 'E2E Date Screen Update Cafe';
const VENUE_PLACE_ID = 'e2e:date-screen-update';

describe('The Date screen update (e2e)', () => {
  let app: INestApplication;
  let server: Server;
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

  const screen = async (who = 'you') => {
    const date: ActiveDateDto | null = (
      await request(server)
        .get('/me/date')
        .query({ tz: TZ })
        .set('Authorization', as(who))
        .expect(200)
    ).body.date;
    if (!date?.change) throw new Error('Expected an active date with slots');
    return { ...date, change: date.change };
  };

  let venueId: string;

  /** `viewerIsB` puts the viewer in the user_b seat, so the partner is user A. */
  const makeDate = async (meetInMinutes: number, viewerIsB = false) =>
    (
      await dates.save(
        dates.create({
          userAId: viewerIsB ? id.leonie : id.you,
          userBId: viewerIsB ? id.you : id.leonie,
          scheduledAt: minutesFromNow(meetInMinutes),
          venueId,
          status: DateStatus.Confirmed,
        }),
      )
    ).id;

  const postTimeSuggestion = (who: string, dateId: string, time: string) =>
    request(server)
      .post(`/dates/${dateId}/suggestions`)
      .set('Authorization', as(who))
      .send({
        kind: 'time',
        time,
        entry: 'coordinate_tile',
        clientId: randomUUID(),
        tz: TZ,
      })
      .expect(201);

  /** A real time suggestion, on the first slot the payload offers the sender. */
  const suggestTime = async (who: string, dateId: string) => {
    const slots: string[] = (await screen(who)).change.slots;
    expect(slots.length).toBeGreaterThan(0);
    return postTimeSuggestion(who, dateId, slots[0]);
  };

  const say = (who: string, dateId: string, body: Record<string, unknown>) =>
    request(server)
      .post(`/dates/${dateId}/chat`)
      .set('Authorization', as(who))
      .send({ clientId: randomUUID(), ...body });

  const imHereRow = (dateId: string, userId: string) =>
    db.query(
      `INSERT INTO date_im_here (date_id, user_id, method, location)
       VALUES ($1, $2, 'gps', ST_SetSRID(ST_MakePoint(13.4, 52.5), 4326)::geography)`,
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
    // Both people are free from an hour ago to ten hours ahead, as a committed window's check-in
    // (what `matchSlots` reads), exactly as change.e2e-spec.ts seeds it.
    for (const who of ['you', 'leonie']) {
      const [w] = await db.query<Array<{ id: string }>>(
        `INSERT INTO check_in_windows (user_id, committed_at, closes_at, motivation, vibes)
         VALUES ($1, now(), $2, 'long_term', ARRAY['coffee_chat']::check_in_vibe_enum[]) RETURNING id`,
        [id[who], new Date(Date.now() + 48 * 60 * MINUTE)],
      );
      await db.query(
        `INSERT INTO check_ins (user_id, availability_start, availability_end, check_in_window_id)
         VALUES ($1, $2, $3, $4)`,
        [
          id[who],
          new Date(Date.now() - 60 * MINUTE),
          new Date(Date.now() + 10 * 60 * MINUTE),
          w.id,
        ],
      );
    }
    await db.query(`DELETE FROM venues WHERE place_id = $1`, [VENUE_PLACE_ID]);
    const [venue] = await db.query<Array<{ id: string }>>(
      `INSERT INTO venues (name, address, location, place_id, place_type)
       VALUES ($1, 'Manteuffelstr. 30, Kreuzberg',
               ST_SetSRID(ST_MakePoint(13.4223, 52.5028), 4326)::geography, $2, 'cafe') RETURNING id`,
      [VENUE_NAME, VENUE_PLACE_ID],
    );
    venueId = venue.id;

    // Agreeing and suggesting push and track; neither should reach a real provider.
    jest
      .spyOn(app.get(AnalyticsService), 'trackServerEvent')
      .mockResolvedValue(undefined);
    jest
      .spyOn(app.get(NotificationDispatchService), 'sendPush')
      .mockResolvedValue({ status: 'sent', delivered: 1 });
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
    await db.query(`DELETE FROM venues WHERE id = $1`, [venueId]);
    await app
      .get<Repository<User>>(getRepositoryToken(User), { strict: false })
      .delete({ phone: In(Object.values(PHONES)) });
    await app.close();
  });

  describe('Cancel my date link (R7)', () => {
    it('stays gone after agreement and follows the new chat opening time', async () => {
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
        .expect(200);
      const agreed = await screen();
      expect(agreed.cancelLinkGone).toBe(true);
      expect(agreed.cancelLinkGoneCause).toBe('suggested_time');
      expect(agreed.meetAt).toBe(before.change.slots[0]);
      expect(Date.parse(agreed.unlockAt)).toBe(
        Date.parse(agreed.meetAt) - 90 * MINUTE,
      );
      expect(agreed.coordinateOpen).toBe(false);
      expect((await screen('leonie')).cancelLinkGone).toBe(false);
    });

    it('stays gone when the only suggestion expires unanswered', async () => {
      const dateId = await makeDate(100);
      await suggestTime('you', dateId);
      // Exercise the exact boundary. PostgreSQL now() can be microseconds ahead of a JS Date.
      const deadline = new Date();
      await db.query(
        `UPDATE date_change_suggestions SET deadline = $2 WHERE date_id = $1 AND status = 'pending'`,
        [dateId, deadline],
      );
      await app.get(ChangeSuggestionsService).expireDue(deadline);
      const rows: Array<{ status: string }> = await db.query(
        `SELECT status FROM date_change_suggestions WHERE date_id = $1`,
        [dateId],
      );
      expect(rows).toEqual([{ status: 'expired' }]);
      expect((await screen()).cancelLinkGone).toBe(true);
    });

    it('stays gone when the viewer’s own suggestion is replaced by the other person’s', async () => {
      const dateId = await makeDate(100);
      // Both slot lists are read before anything is pending, so neither post depends on how a pending row changes them.
      const mySlots: string[] = (await screen('you')).change.slots;
      const theirSlots: string[] = (await screen('leonie')).change.slots;
      expect(mySlots.length).toBeGreaterThan(0);
      expect(theirSlots.length).toBeGreaterThan(0);
      const mine = await postTimeSuggestion('you', dateId, mySlots[0]);
      await postTimeSuggestion('leonie', dateId, theirSlots[0]);

      const [row] = await db.query<Array<{ status: string }>>(
        `SELECT status FROM date_change_suggestions WHERE id = $1`,
        [mine.body.id],
      );
      expect(row.status).toBe('replaced');
      const after = await screen('you');
      expect(after.cancelLinkGone).toBe(true);
      expect(after.cancelLinkGoneCause).toBe('suggested_time');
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
      expect((await screen('leonie')).cancelLinkGone).toBe(false);
    });

    // The chip is hidden then; a resend or an older app can still send it (SHOWUP-220).
    it('stays, and the message is an ordinary one, when "I can’t make it today" comes after the meet time', async () => {
      const dateId = await makeDate(-1);
      const sent = await say('you', dateId, {
        reason: 'cant_make_it',
        body: 'I am so sorry',
      }).expect(201);
      expect(sent.body).toMatchObject({ reason: null, body: 'I am so sorry' });
      expect((await screen()).cancelLinkGoneCause).not.toBe('cant_make_it');
    });

    it('reads it as an ordinary message after your own I’m here, and as the reason after the other person’s', async () => {
      const dateId = await makeDate(5);
      await imHereRow(dateId, id.leonie);
      const late = { reason: 'cant_make_it', body: 'I am so sorry' };
      expect((await say('leonie', dateId, late).expect(201)).body.reason).toBe(
        null,
      );
      expect((await say('you', dateId, late).expect(201)).body.reason).toBe(
        'cant_make_it',
      );
    });

    it('keeps the stronger cause across later messages, scoped to the date and sender', async () => {
      const dateId = await makeDate(70, true);
      await suggestTime('you', dateId);
      await say('you', dateId, {
        reason: 'cant_make_it',
        body: 'I can’t make it today',
      }).expect(201);
      await say('you', dateId, {
        reason: 'running_late',
        body: 'My train is late',
      }).expect(201);
      expect(await screen()).toMatchObject({
        cancelLinkGone: true,
        cancelLinkGoneCause: 'cant_make_it',
      });
      expect(await screen('leonie')).toMatchObject({
        cancelLinkGone: false,
        cancelLinkGoneCause: null,
      });
      await dates.update(dateId, { status: DateStatus.Ended });
      await makeDate(100);
      expect(await screen()).toMatchObject({
        cancelLinkGone: false,
        cancelLinkGoneCause: null,
      });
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
        `INSERT INTO "dates" ("user_a_id", "user_b_id", "scheduled_at", "status")
         VALUES ($1::uuid, $2::uuid, $3, 'ended') RETURNING id`,
        [id.you, id.leonie, minutesFromNow(-3 * 24 * 60)],
      );
      await imHereRow(past.id, id.leonie);
      const body = await screen();
      expect(body.match.showUp).toEqual({ confirmed: 1, counted: 1 });
    });
  });

  describe('match.showUp, the last 5 counted dates (R10)', () => {
    /**
     * Seven finished dates, newest first, the partner on both sides of the table, then the viewer's own active date
     * carrying the partner's I'm here too: a `confirmed` date is not finished, so a stored I'm here on it must not count.
     * Newest five: here, no here, here, no here (timed out), here = 3 of 5. The two older dates are both here, so a
     * record that took the oldest five (4 of 5) or counted the active date (4 of 5) cannot pass by accident.
     */
    const seedRecord = async (viewerIsB: boolean) => {
      const rows: Array<[number, boolean, string, boolean]> = [
        // days ago, partner is user A, status, partner has a stored I'm here
        [1, true, 'ended', true],
        [2, false, 'ended', false],
        [3, true, 'ended', true],
        [4, false, 'timed_out', false],
        [5, true, 'ended', true],
        [6, false, 'ended', true],
        [7, true, 'ended', true],
      ];
      for (const [daysAgo, partnerIsA, status, here] of rows) {
        const [a, b] = partnerIsA ? [id.leonie, id.you] : [id.you, id.leonie];
        const [d] = await db.query<Array<{ id: string }>>(
          `INSERT INTO "dates" ("user_a_id", "user_b_id", "scheduled_at", "status")
           VALUES ($1::uuid, $2::uuid, $3, $4::dates_status_enum) RETURNING id`,
          [a, b, minutesFromNow(-daysAgo * 24 * 60), status],
        );
        if (here) await imHereRow(d.id, id.leonie);
      }
      const active = await makeDate(100, viewerIsB);
      await imHereRow(active, id.leonie);
    };

    it('is the newest five counted dates, the partner as user A and as user B, and never the active date', async () => {
      await seedRecord(false);
      expect((await screen()).match.showUp).toEqual({
        confirmed: 3,
        counted: 5,
      });
    });

    it('reads the same record when the viewer is user B and the partner is user A', async () => {
      await seedRecord(true);
      expect((await screen()).match.showUp).toEqual({
        confirmed: 3,
        counted: 5,
      });
    });
  });

  describe('changeAllowed (R3, R11)', () => {
    it('is true well before meet - 0:45 and false once an I’m here is stored', async () => {
      const dateId = await makeDate(100);
      expect((await screen()).changeAllowed).toBe(true);
      await imHereRow(dateId, id.leonie);
      const after = await screen();
      expect(after.changeAllowed).toBe(false);
    });
  });
});

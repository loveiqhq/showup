import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { randomUUID } from 'crypto';
import request from 'supertest';
import { DataSource, In, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import { AnalyticsService } from './../src/modules/analytics/analytics.service';
import { ChangeSuggestionsService } from './../src/modules/dates/change-suggestions.service';
import { DEV_PARTNER_PHONE } from './../src/modules/date-screen/date-dev.service';
import { DateEntity } from './../src/modules/dates/entities/date.entity';
import { DateStatus } from './../src/modules/dates/util/date-lifecycle';
import { NotificationDispatchService } from './../src/modules/notifications/services/notification-dispatch.service';
import { Profile } from './../src/modules/profiles/entities/profile.entity';
import { User } from './../src/modules/users/entities/user.entity';

/**
 * Date 05 (SHOWUP-196): suggest, agree, expire, the payload and the thread, through the real app and
 * database. The pure rules are `change-suggestions.spec.ts`, the slots `change-slots.spec.ts`.
 *
 * The clock is the real one, so the meet time is "an hour from now" and the zone is a fixed-offset
 * one whose local time is about noon: the slot list (which stops at local midnight) then always has
 * hours in it, whenever the suite runs.
 */
const PHONES = {
  you: '+491701960101',
  leonie: '+491701960102',
  stranger: '+491701960103',
};
const hourNow = new Date().getUTCHours();
const shift = 12 - hourNow;
const TZ =
  shift === 0
    ? 'Etc/GMT'
    : shift > 0
      ? `Etc/GMT-${shift}`
      : `Etc/GMT+${-shift}`;
const VENUE_NAME = 'E2E Change Cafe';
/** The meet place is Café Fräulein's fixture, so suggesting it is "the current place". */
const BINDING_PLACE_ID = 'fixture:cafe-fraeulein';
const KRONE = { lat: 52.5028, lng: 13.4223 };
const MINUTE = 60_000;

interface SentEvent {
  userId: string;
  eventName: string;
  properties?: Record<string, unknown>;
}

describe('Date 05 change time and place (e2e)', () => {
  let app: INestApplication;
  let server: ReturnType<INestApplication['getHttpServer']>;
  let db: DataSource;
  let dates: Repository<DateEntity>;
  const token: Record<string, string> = {};
  const id: Record<string, string> = {};
  let venueId: string;
  let dateId: string;
  let bindingAt: Date;
  let events: SentEvent[];
  let pushes: Array<[string, string, Record<string, string>, unknown]>;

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

  const screen = async (who: string) =>
    (
      await request(server)
        .get('/me/date')
        .query({ tz: TZ })
        .set('Authorization', as(who))
        .expect(200)
    ).body.date;
  /** The slots the viewer may suggest, from the payload, as the picker reads them. */
  const slotsFor = async (who: string): Promise<string[]> =>
    (await screen(who)).change.slots;
  const suggest = (who: string, body: Record<string, unknown>, on = dateId) =>
    request(server)
      .post(`/dates/${on}/suggestions`)
      .set('Authorization', as(who))
      .send({
        entry: 'chat_chip',
        clientId: randomUUID(),
        tz: TZ,
        ...body,
      });
  const suggestTime = (who: string, time: string, extra = {}) =>
    suggest(who, { kind: 'time', time, ...extra });
  const agree = (who: string, sid: string, surface = 'coordinate_card') =>
    request(server)
      .post(`/dates/${dateId}/suggestions/${sid}/agree`)
      .set('Authorization', as(who))
      .send({ surface });
  const keep = (who: string, sid: string) =>
    request(server)
      .post(`/dates/${dateId}/suggestions/${sid}/keep`)
      .set('Authorization', as(who));
  const thread = async (who: string) =>
    (
      await request(server)
        .get(`/dates/${dateId}/suggestions`)
        .set('Authorization', as(who))
        .expect(200)
    ).body as Array<Record<string, any>>;
  const rowOf = async (sid: string) =>
    (
      await db.query<Array<Record<string, any>>>(
        `SELECT * FROM date_change_suggestions WHERE id = $1`,
        [sid],
      )
    )[0];
  const dateRow = () => dates.findOneByOrFail({ id: dateId });

  const addWindow = async (userId: string, from: Date, to: Date) => {
    const [w] = await db.query<Array<{ id: string }>>(
      `INSERT INTO check_in_windows (user_id, committed_at, closes_at, motivation, vibes)
       VALUES ($1, now(), $2, 'long_term', ARRAY['coffee_chat']::check_in_vibe_enum[]) RETURNING id`,
      [userId, new Date(Date.now() + 48 * 3_600_000)],
    );
    await db.query(
      `INSERT INTO check_ins (user_id, availability_start, availability_end, check_in_window_id)
       VALUES ($1, $2, $3, $4)`,
      [userId, from, to, w.id],
    );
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
    // Both people are free from an hour ago to ten hours ahead.
    for (const who of ['you', 'leonie'] as const) {
      await addWindow(
        id[who],
        new Date(Date.now() - 60 * MINUTE),
        new Date(Date.now() + 10 * 60 * MINUTE),
      );
    }
    await db.query(
      `DELETE FROM venues WHERE name = $1 OR place_id LIKE 'fixture:%'`,
      [VENUE_NAME],
    );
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
      .mockImplementation((...args: unknown[]) => {
        pushes.push(args as never);
        return Promise.resolve({ status: 'sent', delivered: 1 } as never);
      });
  });

  beforeEach(async () => {
    events = [];
    pushes = [];
    await dates
      .createQueryBuilder()
      .delete()
      .where('user_a_id IN (:...ids) OR user_b_id IN (:...ids)', {
        ids: [id.you, id.leonie],
      })
      .execute();
    bindingAt = new Date(Date.now() + 60 * MINUTE);
    dateId = (
      await dates.save(
        dates.create({
          userAId: id.you,
          userBId: id.leonie,
          scheduledAt: bindingAt,
          venueId,
          status: DateStatus.Confirmed,
        }),
      )
    ).id;
  });

  afterAll(async () => {
    await dates
      .createQueryBuilder()
      .delete()
      .where('user_a_id IN (:...ids) OR user_b_id IN (:...ids)', {
        ids: [id.you, id.leonie],
      })
      .execute();
    await app
      .get<Repository<User>>(getRepositoryToken(User), { strict: false })
      .delete({ phone: In([...Object.values(PHONES), DEV_PARTNER_PHONE]) });
    await db.query(
      `DELETE FROM venues WHERE name = $1 OR place_id LIKE 'fixture:%'`,
      [VENUE_NAME],
    );
    await app.close();
  });

  describe('suggest', () => {
    it('stores a time suggestion, leaves the binding alone and tells the match', async () => {
      const [slot] = await slotsFor('you');
      const res = await suggestTime('you', slot).expect(201);

      expect(res.body).toMatchObject({
        kind: 'time',
        byYou: true,
        status: 'pending',
        time: slot,
        wasTime: bindingAt.toISOString(),
        wasPlace: { name: VENUE_NAME },
        deadline: new Date(bindingAt.getTime() - 45 * MINUTE).toISOString(),
      });
      const date = await dateRow();
      expect(date.scheduledAt.getTime()).toBe(bindingAt.getTime());
      expect(date.venueId).toBe(venueId);

      const [event] = named('change_suggested');
      expect(named('change_suggested')).toHaveLength(1);
      expect(event.userId).toBe(id.you);
      expect(event.properties).toEqual({
        date_id: dateId,
        suggestion_id: res.body.id,
        kind: 'time',
        entry: 'chat_chip',
        replaces: 'none',
        offset_min: Math.round(
          (new Date(slot).getTime() - bindingAt.getTime()) / MINUTE,
        ),
        minutes_to_deadline: expect.any(Number),
        minutes_before_start: expect.any(Number),
      });
      expect(JSON.stringify(event.properties)).not.toMatch(
        /Lenz|Krone|Fr.ulein|address|lat|lng/i,
      );

      expect(pushes).toHaveLength(1);
      const [to, type, params, data] = pushes[0] as unknown as [
        string,
        string,
        Record<string, string>,
        Record<string, string>,
      ];
      expect([to, type]).toEqual([id.leonie, 'date_change_suggested']);
      expect(params.name).toBe('Max');
      expect(params.deadline).toMatch(/^\d\d:\d\d$/);
      expect(data).toEqual({ type: 'date_change_suggested', dateId });
    });

    it('replaces the open same-kind one whoever sent it, and says whose', async () => {
      const [a, b, c] = await slotsFor('you');
      const first = (await suggestTime('you', a).expect(201)).body;
      // Leonie answers with Suggest another: it replaces YOUR open one.
      const second = (await suggestTime('leonie', b).expect(201)).body;
      // And then you replace your own... no: hers is open, so yours replaces THEIRS again.
      const third = (await suggestTime('you', c).expect(201)).body;

      expect((await rowOf(first.id)).status).toBe('replaced');
      expect((await rowOf(first.id)).replaced_at).not.toBeNull();
      expect((await rowOf(second.id)).status).toBe('replaced');
      expect((await rowOf(third.id)).status).toBe('pending');
      expect(
        named('change_suggested').map((e) => e.properties?.replaces),
      ).toEqual(['none', 'theirs', 'theirs']);

      // Own: the same person suggests twice in a row.
      events = [];
      const [d] = await slotsFor('you');
      await suggestTime('you', d).expect(201);
      expect(named('change_suggested')[0].properties?.replaces).toBe('own');
    });

    it('Suggest another on one that was replaced a moment earlier is a 409, and touches nothing', async () => {
      const [a, b, c] = await slotsFor('you');
      const first = (await suggestTime('leonie', a).expect(201)).body;
      const second = (await suggestTime('leonie', b).expect(201)).body;
      await suggestTime('you', c, { answersId: first.id }).expect(409);
      expect((await rowOf(second.id)).status).toBe('pending');
      // Someone else's date, or no such suggestion: the same answer.
      await suggestTime('you', c, { answersId: randomUUID() }).expect(409);
      await suggestTime('you', c, { answersId: 'x' }).expect(400);
      await suggestTime('you', c, { answersId: second.id }).expect(201);
      expect((await rowOf(second.id)).status).toBe('replaced');
    });

    it('the same Suggest another sent twice at once is stored once, and both answers are that row', async () => {
      const [a, b] = await slotsFor('you');
      const theirs = (await suggestTime('leonie', a).expect(201)).body;
      const twin = { answersId: theirs.id, clientId: randomUUID() };
      const [one, two] = await Promise.all([
        suggestTime('you', b, twin),
        suggestTime('you', b, twin),
      ]);
      expect([one.status, two.status]).toEqual([201, 201]);
      expect(two.body.id).toBe(one.body.id);
    });

    it('is idempotent on clientId: the stored row, no second event or push', async () => {
      const [slot] = await slotsFor('you');
      const clientId = randomUUID();
      const first = await suggestTime('you', slot, { clientId }).expect(201);
      const again = await suggestTime('you', slot, { clientId }).expect(201);
      expect(again.body.id).toBe(first.body.id);
      expect(named('change_suggested')).toHaveLength(1);
      expect(pushes).toHaveLength(1);
      const count = await db.query(
        `SELECT 1 FROM date_change_suggestions WHERE date_id = $1`,
        [dateId],
      );
      expect(count).toHaveLength(1);
    });

    it('answers 409 past meet - 0:45', async () => {
      await dates.update(
        { id: dateId },
        { scheduledAt: new Date(Date.now() + 20 * MINUTE) },
      );
      await suggestTime(
        'you',
        new Date(Date.now() + 45 * MINUTE).toISOString(),
      ).expect(409);
      expect(named('change_suggested')).toHaveLength(0);
    });

    it('answers 409 once either person has a stored I’m here', async () => {
      const [slot] = await slotsFor('you');
      await db.query(
        `INSERT INTO date_im_here (date_id, user_id, method, location)
         VALUES ($1, $2, 'gps', ST_SetSRID(ST_MakePoint(13.4, 52.5), 4326)::geography)`,
        [dateId, id.leonie],
      );
      await suggestTime('you', slot).expect(409);
      expect((await screen('you')).changeAllowed).toBe(false);
    });

    it('answers 409 for a time that is not one of the slots', async () => {
      const [slot] = await slotsFor('you');
      const off = new Date(new Date(slot).getTime() + MINUTE).toISOString();
      await suggestTime('you', off).expect(409);
      // Not later than the meet time either.
      await suggestTime('you', bindingAt.toISOString()).expect(409);
      expect(named('change_suggested')).toHaveLength(0);
    });

    it('answers 400 for a place, whatever it carries, and for a missing time', async () => {
      const [slot] = await slotsFor('you');
      await suggest('you', { kind: 'place', placeId: 'g1' }).expect(400);
      await suggest('you', { kind: 'place', time: slot }).expect(400);
      await suggest('you', { kind: 'time' }).expect(400);
      await suggest('you', { kind: 'time', time: 'soon' }).expect(400);
      await suggest('you', { kind: 'other' }).expect(400);
      expect(named('change_suggested')).toHaveLength(0);
    });

    it('has no change-places route any more', async () => {
      await request(server)
        .get(`/dates/${dateId}/change/places`)
        .set('Authorization', as('you'))
        .expect(404);
    });

    it('answers 403 to a stranger, 404 for an unknown date, 401 without a token', async () => {
      const [slot] = await slotsFor('you');
      await suggestTime('stranger', slot).expect(403);
      await suggestTime('you', slot, {}).expect(201);
      await suggest('you', { kind: 'time', time: slot }, randomUUID()).expect(
        404,
      );
      await request(server)
        .post(`/dates/${dateId}/suggestions`)
        .send({})
        .expect(401);
    });
  });

  describe('agree', () => {
    it('a time on the card moves the meet time and stamps an open chat', async () => {
      const [, slot] = await slotsFor('you');
      const time = (await suggestTime('you', slot).expect(201)).body;
      events = [];
      pushes = [];

      const res = await agree('leonie', time.id).expect(200);

      expect(res.body.status).toBe('agreed');
      expect(res.body.byYou).toBe(false);
      expect(res.body.answeredAt).toEqual(expect.any(String));
      const date = await dateRow();
      expect(date.scheduledAt.toISOString()).toBe(slot);
      expect(date.venueId).toBe(venueId);
      // The next deadline counts from the NEW meet time.
      expect((await screen('you')).change.cutoffAt).toBe(
        new Date(new Date(slot).getTime() - 45 * MINUTE).toISOString(),
      );
      // The chat was open by the old time (an hour away) and is stamped now, so the later time
      // cannot shut it.
      expect(date.coordinateUnlockedAt).not.toBeNull();
      const unlocked = named('coordinate_unlocked');
      expect(unlocked.map((e) => e.userId).sort()).toEqual(
        [id.you, id.leonie].sort(),
      );
      expect(unlocked[0].properties).toEqual({
        minutes_before_start: expect.any(Number),
        cause: 'time',
      });

      const [agreed] = named('change_agreed');
      expect(named('change_agreed')).toHaveLength(1);
      expect(agreed.userId).toBe(id.leonie);
      expect(agreed.properties).toEqual({
        date_id: dateId,
        suggestion_id: time.id,
        kind: 'time',
        surface: 'coordinate_card',
        seconds_since_suggested: expect.any(Number),
        minutes_to_deadline: expect.any(Number),
      });
      const push = pushes.find((p) => p[1] === 'date_change_agreed');
      expect(push?.[0]).toBe(id.you);
      expect(push?.[2]).toEqual({ name: 'Leonie' });
      expect(push?.[3]).toEqual({ type: 'date_change_agreed', dateId });
    });

    it('a time agreed on a chat that is still locked leaves it to the new time', async () => {
      await dates.update(
        { id: dateId },
        { scheduledAt: new Date(Date.now() + 180 * MINUTE) },
      );
      const [slot] = await slotsFor('you');
      const time = (await suggestTime('you', slot).expect(201)).body;
      events = [];
      await agree('leonie', time.id, 'thread').expect(200);
      expect((await dateRow()).coordinateUnlockedAt).toBeNull();
      expect(named('coordinate_unlocked')).toHaveLength(0);
      expect(named('change_agreed')[0].properties?.surface).toBe('thread');
    });

    it('answers 409 and fires nothing for a settled one, the sender, and a late race', async () => {
      const [a, b] = await slotsFor('you');
      const first = (await suggestTime('you', a).expect(201)).body;
      // The sender may not agree to their own.
      await agree('you', first.id).expect(409);
      // A second suggestion replaces the first; the first can no longer be agreed (the race).
      const second = (await suggestTime('you', b).expect(201)).body;
      events = [];
      pushes = [];
      await agree('leonie', first.id).expect(409);
      expect(named('change_agreed')).toHaveLength(0);
      expect(pushes).toHaveLength(0);
      expect((await dateRow()).scheduledAt.getTime()).toBe(bindingAt.getTime());

      await agree('leonie', second.id).expect(200);
      // A repeat by the receiver is answered 200 (a lost response), with no second event; the
      // sender cannot agree to their own.
      await agree('leonie', second.id).expect(200);
      await agree('you', second.id).expect(409);
      expect(named('change_agreed')).toHaveLength(1);
    });

    it('answers 403 to a stranger, 404 for an unknown suggestion', async () => {
      const [slot] = await slotsFor('you');
      const time = (await suggestTime('you', slot).expect(201)).body;
      await agree('stranger', time.id).expect(403);
      await agree('leonie', randomUUID()).expect(404);
      await request(server)
        .post(`/dates/${dateId}/suggestions/${time.id}/agree`)
        .set('Authorization', as('leonie'))
        .send({ surface: 'nowhere' })
        .expect(400);
    });

    it('answers 409 once the deadline has passed', async () => {
      const [a] = await slotsFor('you');
      const late = (await suggestTime('you', a).expect(201)).body;
      await db.query(
        `UPDATE date_change_suggestions SET deadline = now() - interval '1 minute' WHERE id = $1`,
        [late.id],
      );
      await agree('leonie', late.id).expect(409);
    });

    it('an open suggestion stays answerable after an I’m here, until its deadline', async () => {
      const [, b] = await slotsFor('you');
      const fresh = (await suggestTime('you', b).expect(201)).body;
      await db.query(
        `INSERT INTO date_im_here (date_id, user_id, method, location)
         VALUES ($1, $2, 'gps', ST_SetSRID(ST_MakePoint(13.4, 52.5), 4326)::geography)`,
        [dateId, id.you],
      );
      const me = await screen('leonie');
      // New suggestions are over, but the open request is still on the card.
      expect(me.changeAllowed).toBe(false);
      expect(me.changeRequest.id).toBe(fresh.id);
      await agree('leonie', fresh.id).expect(200);
      expect((await dateRow()).scheduledAt.toISOString()).toBe(b);
    });

    it('the receiver agreeing again (a lost response) gets 200, with no second event, push or move', async () => {
      const [slot] = await slotsFor('you');
      const time = (await suggestTime('you', slot).expect(201)).body;
      await agree('leonie', time.id).expect(200);
      events = [];
      pushes = [];
      const again = await agree('leonie', time.id).expect(200);
      expect(again.body).toMatchObject({ id: time.id, status: 'agreed' });
      expect(events).toHaveLength(0);
      expect(pushes).toHaveLength(0);
      expect((await dateRow()).scheduledAt.toISOString()).toBe(slot);
    });
  });

  describe('keep the original', () => {
    it('closes it as kept for both, moves nothing, fires change_kept once and pushes nobody', async () => {
      const [slot] = await slotsFor('you');
      const time = (await suggestTime('you', slot).expect(201)).body;
      const before = await dateRow();
      events = [];
      pushes = [];

      const res = await keep('leonie', time.id).expect(200);

      expect(res.body).toMatchObject({
        id: time.id,
        status: 'kept',
        byYou: false,
        answeredAt: expect.any(String),
      });
      const after = await dateRow();
      expect(after.scheduledAt.getTime()).toBe(before.scheduledAt.getTime());
      expect(after.venueId).toBe(before.venueId);
      expect(events.map((e) => [e.eventName, e.userId, e.properties])).toEqual([
        [
          'change_kept',
          id.leonie,
          {
            date_id: dateId,
            suggestion_id: time.id,
            kind: 'time',
            seconds_since_suggested: expect.any(Number),
            minutes_to_deadline: expect.any(Number),
          },
        ],
      ]);
      expect(pushes).toHaveLength(0);
      for (const who of ['you', 'leonie']) {
        expect((await thread(who))[0].status).toBe('kept');
        const me = await screen(who);
        expect(me.changeRequest).toBeNull();
        expect(me.change.pending).toEqual([]);
        // Nothing limits how often: a time can be suggested again.
        expect(me.changeAllowed).toBe(true);
      }
      // Kept, it never expires and nobody can agree or keep again.
      await db.query(
        `UPDATE date_change_suggestions SET deadline = now() - interval '1 minute' WHERE id = $1`,
        [time.id],
      );
      expect(await app.get(ChangeSuggestionsService).expireDue()).toBe(0);
      await agree('leonie', time.id).expect(409);
      await keep('leonie', time.id).expect(409);
      expect(named('change_kept')).toHaveLength(1);
      expect(named('change_agreed')).toHaveLength(0);
      expect(named('change_expired')).toHaveLength(0);
      await suggestTime('you', slot).expect(201);
    });

    it('is refused for the sender, a replaced, agreed or late one, a finished date and a stranger', async () => {
      const [a, b] = await slotsFor('you');
      const first = (await suggestTime('you', a).expect(201)).body;
      await keep('you', first.id).expect(409);
      await keep('stranger', first.id).expect(403);
      await keep('leonie', randomUUID()).expect(404);
      const second = (await suggestTime('you', b).expect(201)).body;
      events = [];
      await keep('leonie', first.id).expect(409);
      await db.query(
        `UPDATE date_change_suggestions SET deadline = now() - interval '1 minute' WHERE id = $1`,
        [second.id],
      );
      await keep('leonie', second.id).expect(409);
      const third = (await suggestTime('you', a).expect(201)).body;
      await agree('leonie', third.id).expect(200);
      await keep('leonie', third.id).expect(409);
      const fourth = (await suggestTime('you', b).expect(201)).body;
      await dates.update({ id: dateId }, { status: DateStatus.Cancelled });
      await keep('leonie', fourth.id).expect(409);
      expect(named('change_kept')).toHaveLength(0);
    });

    it('agree and keep at the same moment: exactly one wins', async () => {
      const [slot] = await slotsFor('you');
      const time = (await suggestTime('you', slot).expect(201)).body;
      events = [];
      const results = await Promise.all([
        agree('leonie', time.id),
        keep('leonie', time.id),
      ]);
      expect(results.map((r) => r.status).sort()).toEqual([200, 409]);
      expect(named('change_agreed').length + named('change_kept').length).toBe(
        1,
      );
    });
  });

  describe('expiry', () => {
    it('expires only pending rows past the deadline, snapshots the binding, one event and both pushes', async () => {
      const [a, b] = await slotsFor('you');
      const replaced = (await suggestTime('you', a).expect(201)).body;
      const time = (await suggestTime('you', b).expect(201)).body; // replaces `replaced`
      // The replaced one is past its deadline too: it must never expire.
      await db.query(
        `UPDATE date_change_suggestions SET deadline = now() - interval '5 minutes'
          WHERE id IN ($1, $2)`,
        [replaced.id, time.id],
      );
      events = [];
      pushes = [];

      const expired = await app.get(ChangeSuggestionsService).expireDue();

      expect(expired).toBe(1);
      const row = await rowOf(time.id);
      expect(row.status).toBe('expired');
      expect(row.expired_at).not.toBeNull();
      expect(row.expired_binding_time.getTime()).toBe(bindingAt.getTime());
      expect(row.expired_binding_place_name).toBe(VENUE_NAME);
      expect((await rowOf(replaced.id)).status).toBe('replaced');

      expect(named('change_expired')).toHaveLength(1);
      expect(named('change_expired')[0].properties).toEqual({
        date_id: dateId,
        suggestion_id: time.id,
        kind: 'time',
      });
      const expiredPushes = pushes.filter(
        (p) => p[1] === 'date_change_expired',
      );
      expect(expiredPushes.map((p) => p[0]).sort()).toEqual(
        [id.you, id.leonie].sort(),
      );
      expect(expiredPushes[0][3]).toEqual({
        type: 'date_change_expired',
        dateId,
      });

      // A second run finds nothing: nothing fires twice.
      events = [];
      pushes = [];
      expect(await app.get(ChangeSuggestionsService).expireDue()).toBe(0);
      expect(events).toHaveLength(0);
      expect(pushes).toHaveLength(0);

      // An expired one cannot be agreed.
      await agree('leonie', time.id).expect(409);
    });

    it('does not touch a date that is no longer confirmed', async () => {
      const [slot] = await slotsFor('you');
      const time = (await suggestTime('you', slot).expect(201)).body;
      await db.query(
        `UPDATE date_change_suggestions SET deadline = now() - interval '1 minute' WHERE id = $1`,
        [time.id],
      );
      await dates.update({ id: dateId }, { status: DateStatus.Cancelled });
      events = [];
      expect(await app.get(ChangeSuggestionsService).expireDue()).toBe(0);
      expect(events).toHaveLength(0);
    });
  });

  describe('the payload and the thread', () => {
    it('GET /me/date carries change and changeRequest for each person', async () => {
      const slots = await slotsFor('you');
      expect(slots.length).toBeGreaterThan(2);
      expect([...slots].sort()).toEqual(slots);
      expect(new Date(slots[0]).getTime()).toBeGreaterThan(bindingAt.getTime());

      const time = (await suggestTime('you', slots[0]).expect(201)).body;
      const mine = await screen('you');
      const theirs = await screen('leonie');

      expect(mine.change).toMatchObject({
        cutoffAt: new Date(bindingAt.getTime() - 45 * MINUTE).toISOString(),
      });
      expect(mine.change.timeWas).toBeUndefined();
      expect(mine.changeAllowed).toBe(true);
      expect(mine.change.pending).toHaveLength(1);
      expect(mine.change.pending[0]).toMatchObject({
        id: time.id,
        byYou: true,
      });
      expect(mine.changeRequest).toBeNull();
      expect(theirs.changeRequest).toMatchObject({
        id: time.id,
        kind: 'time',
        byYou: false,
        time: slots[0],
      });
      expect(theirs.change.pending[0].byYou).toBe(false);
    });

    it('an agreed change fills timeWas and clears the request', async () => {
      const [a] = await slotsFor('you');
      const time = (await suggestTime('you', a).expect(201)).body;
      await agree('leonie', time.id).expect(200);
      const me = await screen('you');
      expect(me.change.timeWas).toBe(bindingAt.toISOString());
      expect(me.meetAt).toBe(a);
      expect(me.changeRequest).toBeNull();
      expect(me.change.pending).toEqual([]);
    });

    it('one made before messaging opened says when it did, once it has; one made after does not', async () => {
      const [a] = await slotsFor('you');
      const early = (await suggestTime('you', a).expect(201)).body;
      // The date is an hour away, so messaging opened half an hour ago. Made two hours ago:
      await db.query(
        `UPDATE date_change_suggestions SET created_at = now() - interval '2 hours' WHERE id = $1`,
        [early.id],
      );
      const opened = new Date(bindingAt.getTime() - 90 * MINUTE).toISOString();
      for (const who of ['you', 'leonie']) {
        expect((await thread(who))[0].messagingOpenedAt).toBe(opened);
      }
      const late = (await suggestTime('leonie', a).expect(201)).body;
      const items = await thread('you');
      expect(items.map((i) => [i.id, i.messagingOpenedAt])).toEqual([
        [early.id, opened],
        [late.id, undefined],
      ]);
    });

    it('of the stored place suggestions only a retired one is read, and never on the Date screen', async () => {
      const store = (status: string) =>
        db.query<Array<{ id: string }>>(
          `INSERT INTO date_change_suggestions
             (date_id, sender_id, kind, place_id, place_name, place_type, place_address, place_location,
              was_time, was_venue_id, was_place_name, status, deadline, entry, client_id, answered_at)
           VALUES ($1, $2, 'place', 'g1', 'Bar Lenz', 'bar', 'Lausitzer Platz 9, Kreuzberg',
                   ST_SetSRID(ST_MakePoint(13.42, 52.49), 4326)::geography,
                   $3, $4, $5, $6::change_status, now() + interval '10 minutes', 'chat_chip',
                   gen_random_uuid(), now())
           RETURNING id`,
          [dateId, id.leonie, bindingAt, venueId, VENUE_NAME, status],
        );
      for (const status of ['agreed', 'replaced', 'expired', 'pending']) {
        await store(status);
      }
      const [retired] = await store('retired');
      const items = await thread('you');
      expect(items.map((i) => i.id)).toEqual([retired.id]);
      expect(items[0]).toMatchObject({
        kind: 'place',
        status: 'retired',
        place: { name: 'Bar Lenz', address: 'Lausitzer Platz 9, Kreuzberg' },
        wasPlace: { name: VENUE_NAME },
        answeredAt: expect.any(String),
      });
      const me = await screen('you');
      expect(me.changeRequest).toBeNull();
      expect(me.change.pending).toEqual([]);
      expect(me.change.timeWas).toBeUndefined();
      await agree('you', retired.id).expect(404);
      await keep('you', retired.id).expect(404);
    });

    it('the thread lists every suggestion with its history, oldest first', async () => {
      const [a, b] = await slotsFor('you');
      const first = (await suggestTime('you', a).expect(201)).body;
      const second = (await suggestTime('leonie', b).expect(201)).body;
      await agree('you', second.id, 'thread').expect(200);
      const [c] = await slotsFor('you');
      const third = (await suggestTime('you', c).expect(201)).body;
      await db.query(
        `UPDATE date_change_suggestions SET deadline = now() - interval '1 minute' WHERE id = $1`,
        [third.id],
      );
      await app.get(ChangeSuggestionsService).expireDue();

      const items = await thread('you');
      expect(items.map((i) => [i.id, i.status])).toEqual([
        [first.id, 'replaced'],
        [second.id, 'agreed'],
        [third.id, 'expired'],
      ]);
      expect(items[1]).toMatchObject({
        byYou: false,
        answeredAt: expect.any(String),
      });
      expect(items[2]).toMatchObject({
        expiredAt: expect.any(String),
        // What stayed binding when it expired: the agreed time.
        expiredBindingTime: b,
      });
      expect((await thread('leonie'))[1].byYou).toBe(true);
      await request(server)
        .get(`/dates/${dateId}/suggestions`)
        .set('Authorization', as('stranger'))
        .expect(403);
    });

    it('leaves the existing chat read an array of messages', async () => {
      const res = await request(server)
        .get(`/dates/${dateId}/chat`)
        .set('Authorization', as('you'))
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
    });
  });

  describe('dev routes (the test match)', () => {
    it('suggest, agree, keep and expire for the caller through the real path', async () => {
      const dev = (path: string, body: object = {}) =>
        request(server)
          .post(`/dev/date${path}`)
          .set('Authorization', as('you'))
          .send(body);
      // The dev menu refuses while the caller has a date with a real person: end this one.
      await dates.update({ id: dateId }, { status: DateStatus.Cancelled });
      await dev('', { minutesFromNow: 120 }).expect(204);

      await dev('/change', { minutesLater: 30 }).expect(204);
      let me = await screen('you');
      expect(me.changeRequest).toMatchObject({ kind: 'time', byYou: false });
      const wanted = new Date(me.meetAt).getTime() + 30 * MINUTE;
      expect(new Date(me.changeRequest.time).getTime()).toBeGreaterThanOrEqual(
        wanted,
      );
      // The match agrees to the CALLER's suggestion, and the caller has none yet.
      await dev('/change/agree').expect(404);
      await dev('/change/keep').expect(404);

      // The caller answers hers on the real route.
      await request(server)
        .post(`/dates/${me.id}/suggestions/${me.changeRequest.id}/agree`)
        .set('Authorization', as('you'))
        .send({ surface: 'coordinate_card' })
        .expect(200);
      me = await screen('you');
      expect(me.change.timeWas).toBeDefined();

      // The caller suggests twice; the match agrees to the first and keeps the original on the second.
      for (const [path, status] of [
        ['/change/agree', 'agreed'],
        ['/change/keep', 'kept'],
      ]) {
        const slot = me.change.slots[0];
        const sent = await suggest(
          'you',
          { kind: 'time', time: slot },
          me.id,
        ).expect(201);
        await dev(path).expect(204);
        expect((await rowOf(sent.body.id)).status).toBe(status);
        const before = me.meetAt;
        me = await screen('you');
        expect(me.meetAt).toBe(status === 'agreed' ? slot : before);
        expect(me.change.pending).toEqual([]);
      }

      await dev('/change').expect(204);
      me = await screen('you');
      expect(me.changeRequest).toMatchObject({ kind: 'time' });

      await dev('/change/expire').expect(204);
      me = await screen('you');
      expect(me.changeRequest).toBeNull();
      const items = (
        await request(server)
          .get(`/dates/${me.id}/suggestions`)
          .set('Authorization', as('you'))
          .expect(200)
      ).body as Array<Record<string, any>>;
      expect(items.at(-1)?.status).toBe('expired');
    });
  });
});

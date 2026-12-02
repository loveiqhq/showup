import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import request from 'supertest';
import { DataSource, In, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import { AnalyticsService } from './../src/modules/analytics/analytics.service';
import { DEV_PARTNER_PHONE } from './../src/modules/date-screen/date-dev.service';
import { DateEntity } from './../src/modules/dates/entities/date.entity';
import { EndReason } from './../src/modules/dates/util/date-end';
import { DateStatus } from './../src/modules/dates/util/date-lifecycle';
import { Profile } from './../src/modules/profiles/entities/profile.entity';
import { User } from './../src/modules/users/entities/user.entity';

/**
 * Review 01 (SHOWUP-203): the review store and `POST /dates/:id/review`, through the real app and
 * database. The pure rules are `review-rules.spec.ts`, the service's mocked paths
 * `reviews.service.spec.ts`.
 */
const PHONES = {
  you: '+491701980101',
  leonie: '+491701980102',
  eve: '+491701980103',
};
const TYPED_PLACE = 'Cafe Mitte Hinterhof';
const TYPED_TIME = '19:35';

interface SentEvent {
  userId: string;
  eventName: string;
  properties?: Record<string, unknown>;
}

const FULL = {
  selfAttendance: 'on_time',
  partnerAttendance: 'on_time',
  metAtPlace: false,
  metPlaceText: TYPED_PLACE,
  metAtTime: false,
  metTime: TYPED_TIME,
  vibe: 'see_again',
  charmIds: ['spark', 'kind', 'spark'],
};
const SIMPLE = {
  selfAttendance: 'on_time',
  partnerAttendance: 'on_time',
  metAtPlace: true,
  metAtTime: true,
  vibe: 'not_my_vibe',
};

describe('Review 01 rate the date (e2e)', () => {
  let app: INestApplication;
  let server: ReturnType<INestApplication['getHttpServer']>;
  let db: DataSource;
  let dates: Repository<DateEntity>;
  const token: Record<string, string> = {};
  const id: Record<string, string> = {};
  let dateId: string;
  let events: SentEvent[];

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
  const send = (who: string, body: unknown, on = dateId) =>
    request(server)
      .post(`/dates/${on}/review`)
      .set('Authorization', as(who))
      .send(body as object);
  const me = (who: string) =>
    request(server).get('/me/date').set('Authorization', as(who)).expect(200);
  const reviews = (on = dateId) =>
    db.query<Array<{ user_id: string; variant: string; charm_ids: string[] }>>(
      `SELECT user_id, variant, charm_ids FROM date_reviews WHERE date_id = $1`,
      [on],
    );
  const counts = async (who: string) =>
    Object.fromEntries(
      (
        await db.query<Array<{ charm_id: string; count: number }>>(
          `SELECT charm_id, count FROM charm_counts WHERE receiver_id = $1`,
          [id[who]],
        )
      ).map((r) => [r.charm_id, r.count]),
    );
  /** An ended date between you (the ender) and Leonie. */
  const newDate = async (
    over: Partial<DateEntity> = {},
    pair: [string, string] = [id.you, id.leonie],
  ) => {
    await dates
      .createQueryBuilder()
      .delete()
      .where('user_a_id IN (:...ids) OR user_b_id IN (:...ids)', {
        ids: [id.you, id.leonie, id.eve],
      })
      .execute();
    const [a, b] = [...pair].sort();
    dateId = (
      await dates.save(
        dates.create({
          userAId: a,
          userBId: b,
          scheduledAt: new Date(Date.now() - 3 * 3_600_000),
          status: DateStatus.Ended,
          endReason: EndReason.Met,
          endedById: id.you,
          endedAt: new Date(),
          ...over,
        }),
      )
    ).id;
  };

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        transform: true,
        forbidNonWhitelisted: true,
      }),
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
      ['eve', 'Eve'],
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
  });

  beforeEach(async () => {
    events = [];
    await newDate();
  });

  afterAll(async () => {
    await dates
      .createQueryBuilder()
      .delete()
      .where('user_a_id IN (:...ids) OR user_b_id IN (:...ids)', {
        ids: [id.you, id.leonie, id.eve],
      })
      .execute();
    await app
      .get<Repository<User>>(getRepositoryToken(User), { strict: false })
      .delete({ phone: In([...Object.values(PHONES), DEV_PARTNER_PHONE]) });
    await app.close();
  });

  it('401 without a token', async () => {
    await request(server)
      .post(`/dates/${dateId}/review`)
      .send(SIMPLE)
      .expect(401);
  });

  describe('the first send', () => {
    it('answers 200, stores ONE review, keeps the typed text apart and counts the charms on the match', async () => {
      const res = await send('you', FULL).expect(200);
      expect(res.body).toEqual({ reviewSent: true });

      const rows = await reviews();
      expect(rows).toHaveLength(1);
      expect(rows[0]).toMatchObject({
        user_id: id.you,
        variant: 'normal',
        charm_ids: ['spark', 'kind'],
      });
      const free = await db.query<
        Array<{ met_place_text: string; met_time_text: string }>
      >(`SELECT met_place_text, met_time_text FROM date_review_free_text`);
      expect(free).toEqual([
        { met_place_text: TYPED_PLACE, met_time_text: TYPED_TIME },
      ]);
      // The typed text is in no column of the review row itself.
      expect(JSON.stringify(rows)).not.toContain(TYPED_PLACE);
      expect(await counts('leonie')).toEqual({ spark: 1, kind: 1 });
      expect(await counts('you')).toEqual({});
    });

    it('fires rating_submitted once, with the registry fields, and never the typed text or the match id', async () => {
      await send('you', FULL).expect(200);
      expect(named('rating_submitted')).toHaveLength(1);
      const e = named('rating_submitted')[0];
      expect(e.userId).toBe(id.you);
      expect(e.properties).toEqual({
        date_id: dateId,
        variant: 'normal',
        end_reason: 'met',
        self_attendance: 'on_time',
        partner_attendance: 'on_time',
        met_at_place: false,
        met_at_time: false,
        vibe: 'see_again',
        would_meet_again: true,
        charm_ids: ['spark', 'kind'],
        charm_count: 2,
      });
      const text = JSON.stringify(events);
      expect(text).not.toContain(TYPED_PLACE);
      expect(text).not.toContain(TYPED_TIME);
      expect(text).not.toContain(id.leonie);
    });

    it('a No for yourself stores attendance only and leaves the rest absent in the event', async () => {
      await send('you', {
        selfAttendance: 'no',
        partnerAttendance: 'on_time',
      }).expect(200);
      const e = named('rating_submitted')[0];
      expect(e.properties).toEqual({
        date_id: dateId,
        variant: 'normal',
        end_reason: 'met',
        self_attendance: 'no',
        partner_attendance: 'on_time',
        charm_ids: [],
        charm_count: 0,
      });
    });
  });

  describe('a second send', () => {
    it('answers success with ONE row, no second event and no second count', async () => {
      await send('you', FULL).expect(200);
      const again = await send('you', FULL).expect(200);
      expect(again.body).toEqual({ reviewSent: true });
      expect(await reviews()).toHaveLength(1);
      expect(named('rating_submitted')).toHaveLength(1);
      expect(await counts('leonie')).toEqual({ spark: 1, kind: 1 });
    });

    it('two sends at once store one review', async () => {
      const both = await Promise.all([send('you', FULL), send('you', FULL)]);
      expect(both.map((r) => r.status)).toEqual([200, 200]);
      expect(await reviews()).toHaveLength(1);
      expect(named('rating_submitted')).toHaveLength(1);
      expect(await counts('leonie')).toEqual({ spark: 1, kind: 1 });
    });

    it('does not depend on the other person: each person has their own review', async () => {
      await send('you', FULL).expect(200);
      await send('leonie', { ...FULL, charmIds: ['spark'] }).expect(200);
      expect(await reviews()).toHaveLength(2);
      expect(await counts('leonie')).toEqual({ spark: 1, kind: 1 });
      expect(await counts('you')).toEqual({ spark: 1 });
    });
  });

  describe('refusals', () => {
    it.each([
      ['a missing vibe', { ...SIMPLE, vibe: undefined }],
      ['a missing place answer', { ...SIMPLE, metAtPlace: undefined }],
      ['a missing attendance', { ...SIMPLE, partnerAttendance: undefined }],
      ['place No with no place', { ...SIMPLE, metAtPlace: false }],
      [
        'place No with a blank place',
        { ...SIMPLE, metAtPlace: false, metPlaceText: '  ' },
      ],
      ['time No with no time', { ...SIMPLE, metAtTime: false }],
      [
        'time No with a bad time',
        { ...SIMPLE, metAtTime: false, metTime: '7:30pm' },
      ],
      ['a place text after Yes', { ...SIMPLE, metPlaceText: 'x' }],
      [
        'an unknown charm',
        { ...SIMPLE, vibe: 'see_again', charmIds: ['sparkle'] },
      ],
      ['charms after not_my_vibe', { ...SIMPLE, charmIds: ['spark'] }],
      ['an unknown vibe', { ...SIMPLE, vibe: 'love' }],
      ['a key nobody asked for', { ...SIMPLE, stars: 5 }],
      [
        'place, time and vibe after a No for yourself',
        { ...SIMPLE, selfAttendance: 'no' },
      ],
      ['null for selfAttendance', { ...SIMPLE, selfAttendance: null }],
      ['null for partnerAttendance', { ...SIMPLE, partnerAttendance: null }],
      [
        'null for metAtPlace with a place text',
        { ...SIMPLE, metAtPlace: null, metPlaceText: TYPED_PLACE },
      ],
      [
        'null for metAtTime with a time',
        { ...SIMPLE, metAtTime: null, metTime: TYPED_TIME },
      ],
      ['null for vibe', { ...SIMPLE, vibe: null }],
      ['null for metPlaceText after Yes', { ...SIMPLE, metPlaceText: null }],
      ['null for metTime after Yes', { ...SIMPLE, metTime: null }],
      [
        'null for metPlaceText after No',
        { ...SIMPLE, metAtPlace: false, metPlaceText: null },
      ],
      [
        'null for metTime after No',
        { ...SIMPLE, metAtTime: false, metTime: null },
      ],
      ['null for charmIds', { ...SIMPLE, vibe: 'see_again', charmIds: null }],
      ['null for charmIds after not_my_vibe', { ...SIMPLE, charmIds: null }],
      [
        'null for every answer after a No',
        {
          selfAttendance: 'no',
          partnerAttendance: 'on_time',
          metAtPlace: null,
          metAtTime: null,
          metPlaceText: null,
          metTime: null,
          vibe: null,
          charmIds: null,
        },
      ],
      [
        'place, time and vibe after a No for the match',
        { ...SIMPLE, partnerAttendance: 'no' },
      ],
    ])('400 for %s, and nothing is stored', async (_name, body) => {
      await send('you', body).expect(400);
      expect(await reviews()).toHaveLength(0);
      expect(named('rating_submitted')).toHaveLength(0);
      expect(await counts('leonie')).toEqual({});
    });

    it("409 not_on_date for someone else's date", async () => {
      const res = await send('eve', SIMPLE).expect(409);
      expect(res.body).toMatchObject({ statusCode: 409, code: 'not_on_date' });
      expect(await reviews()).toHaveLength(0);
    });

    it('409 date_not_ended while the date is still confirmed', async () => {
      await newDate({
        status: DateStatus.Confirmed,
        endReason: null,
        endedById: null,
        endedAt: null,
      });
      const res = await send('you', SIMPLE).expect(409);
      expect(res.body).toMatchObject({ code: 'date_not_ended' });
    });

    it('409 review_not_required after an end in the chat', async () => {
      await newDate({ status: DateStatus.EndedInChat, endReason: null });
      const res = await send('you', SIMPLE).expect(409);
      expect(res.body).toMatchObject({ code: 'review_not_required' });
    });

    it('409 review_not_required for the match of a cancel', async () => {
      await newDate({
        status: DateStatus.Cancelled,
        endReason: null,
        endedById: null,
        endedAt: null,
        cancelledById: id.you,
        penaltyPoints: 10,
      });
      const res = await send('leonie', SIMPLE).expect(409);
      expect(res.body).toMatchObject({ code: 'review_not_required' });
    });

    it('404 for a date that does not exist, 400 for an id that is not a uuid', async () => {
      await send('you', SIMPLE, '00000000-0000-4000-8000-0000000000ff').expect(
        404,
      );
      await send('you', SIMPLE, 'not-a-uuid').expect(400);
    });
  });

  describe('the variant per person', () => {
    it('a timed-out date gives both people the normal review', async () => {
      await newDate({
        status: DateStatus.TimedOut,
        endReason: EndReason.TimedOut,
        endedById: null,
      });
      await send('you', SIMPLE).expect(200);
      await send('leonie', SIMPLE).expect(200);
      expect((await reviews()).map((r) => r.variant)).toEqual([
        'normal',
        'normal',
      ]);
      expect(
        named('rating_submitted').map((e) => e.properties?.end_reason),
      ).toEqual(['timed_out', 'timed_out']);
    });

    it("stores a partner No without the waiting-branch answers until Review 02, and the other person's claimed variant is not built yet", async () => {
      await newDate({ endReason: EndReason.PartnerNoShow });
      await send('you', {
        selfAttendance: 'on_time',
        partnerAttendance: 'no',
      }).expect(200);
      const res = await send('leonie', SIMPLE).expect(409);
      expect(res.body).toMatchObject({ code: 'review_variant_unsupported' });
    });
  });

  describe('the date read', () => {
    it('carries reviewVariant and reviewSent for the viewer, and flips only the sender', async () => {
      const before = (await me('you')).body.ended;
      expect(before).toMatchObject({
        dateId,
        reason: 'met',
        reviewVariant: 'normal',
        reviewSent: false,
      });
      await send('you', FULL).expect(200);
      expect((await me('you')).body.ended).toMatchObject({
        reviewVariant: 'normal',
        reviewSent: true,
      });
      expect((await me('leonie')).body.ended).toMatchObject({
        reviewVariant: 'normal',
        reviewSent: false,
      });
    });

    it('names the variant of each person after a no-show and a report', async () => {
      await newDate({ endReason: EndReason.PartnerNoShow });
      expect((await me('you')).body.ended.reviewVariant).toBe('normal');
      expect((await me('leonie')).body.ended.reviewVariant).toBe(
        'claimed_no_show',
      );
      await newDate({ endReason: EndReason.Uncomfortable });
      expect((await me('you')).body.ended.reviewVariant).toBe('uncomfortable');
      expect((await me('leonie')).body.ended.reviewVariant).toBe(
        'claimed_discomfort',
      );
    });

    it('has no reviewVariant after an end in the chat', async () => {
      await newDate({ status: DateStatus.EndedInChat, endReason: null });
      const ended = (await me('you')).body.ended;
      expect(ended).toMatchObject({ reason: 'chat' });
      expect(ended).not.toHaveProperty('reviewVariant');
      expect(ended).not.toHaveProperty('reviewSent');
    });

    it('never carries the typed text or a charm giver, for either person', async () => {
      await send('you', FULL).expect(200);
      await send('leonie', FULL).expect(200);
      for (const who of ['you', 'leonie']) {
        const body = JSON.stringify((await me(who)).body);
        expect(body).not.toContain(TYPED_PLACE);
        expect(body).not.toContain(TYPED_TIME);
        expect(body).not.toMatch(
          /met_place_text|metPlaceText|met_time_text|charmIds|charm_ids/,
        );
      }
    });
  });
});

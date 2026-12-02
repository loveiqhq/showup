import { INestApplication, ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import request from 'supertest';
import { DataSource, In, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import { DEV_PARTNER_PHONE } from './../src/modules/date-screen/date-dev.service';
import { DateEntity } from './../src/modules/dates/entities/date.entity';
import { EndReason } from './../src/modules/dates/util/date-end';
import { DateStatus } from './../src/modules/dates/util/date-lifecycle';
import { User } from './../src/modules/users/entities/user.entity';

/**
 * Review 01's block (SHOWUP-203, Esma's D2): Search, Likes and Instant refuse a person whose review of
 * an ended date is unsent. Built and OFF; the switch is flipped per test through the ConfigService.
 * The pure rules are `review-lock.spec.ts`, the service's mocked paths `review-block.service.spec.ts`.
 *
 * Instant has no server endpoint yet (the Check-In ticket says it is ticketed later), so there is
 * nothing to call; the block covers the queue, grid, availability, likes tab, POST /likes and discovery.
 */
const PHONES = {
  you: '+491701970101',
  leonie: '+491701970102',
  eve: '+491701970103',
};
const SIMPLE = {
  selfAttendance: 'on_time',
  partnerAttendance: 'on_time',
  metAtPlace: true,
  metAtTime: true,
  vibe: 'see_again',
};
const NINETY_DAYS = 90 * 24 * 3_600_000;

describe('Review 01 the Search / Likes / Instant block (e2e)', () => {
  let app: INestApplication;
  let server: ReturnType<INestApplication['getHttpServer']>;
  let db: DataSource;
  let dates: Repository<DateEntity>;
  let config: ConfigService;
  let spy: jest.SpyInstance | undefined;
  const token: Record<string, string> = {};
  const id: Record<string, string> = {};
  let dateId: string;

  const as = (who: string) => `Bearer ${token[who]}`;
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
  /** `'true'` turns the block on; undefined or anything else leaves it off. */
  const setSwitch = (flag: string | undefined) => {
    spy?.mockRestore();
    const real = config.get.bind(config);
    spy = jest
      .spyOn(config, 'get')
      .mockImplementation((key: string, ...rest: unknown[]) =>
        key === 'REVIEW_BLOCK_ENABLED'
          ? flag
          : (real as (k: string, ...r: unknown[]) => unknown)(key, ...rest),
      );
  };
  const newDate = async (over: Partial<DateEntity> = {}) => {
    await dates
      .createQueryBuilder()
      .delete()
      .where('user_a_id IN (:...ids) OR user_b_id IN (:...ids)', {
        ids: [id.you, id.leonie, id.eve],
      })
      .execute();
    const [a, b] = [id.you, id.leonie].sort();
    dateId = (
      await dates.save(
        dates.create({
          userAId: a,
          userBId: b,
          // Months ago: there is no timeout, so an old ended date still blocks.
          scheduledAt: new Date(Date.now() - NINETY_DAYS),
          status: DateStatus.Ended,
          endReason: EndReason.Met,
          endedById: id.you,
          endedAt: new Date(Date.now() - NINETY_DAYS),
          ...over,
        }),
      )
    ).id;
  };
  const send = (who: string) =>
    request(server)
      .post(`/dates/${dateId}/review`)
      .set('Authorization', as(who))
      .send(SIMPLE);

  type Call = (who: string) => request.Test;
  const queue: Call = (who) =>
    request(server).get('/search/queue').set('Authorization', as(who));
  /**
   * Each guarded endpoint with the status it answers a person the block lets through. These people
   * have no Check-In, so every read is an empty 200; a like to Eve is saved and answers 201; a
   * `Not interested` pass answers 204 (the same codes `search.e2e-spec.ts` and `search-premium.e2e-spec.ts` see).
   */
  const endpoints: Array<[string, Call, number]> = [
    ['GET /search/queue', queue, 200],
    [
      'GET /search/grid',
      (who) =>
        request(server).get('/search/grid').set('Authorization', as(who)),
      200,
    ],
    [
      'POST /search/availability',
      (who) =>
        request(server)
          .post('/search/availability')
          .set('Authorization', as(who))
          .send({ userIds: [id.eve] }),
      200,
    ],
    [
      'GET /me/likes/received',
      (who) =>
        request(server).get('/me/likes/received').set('Authorization', as(who)),
      200,
    ],
    [
      'POST /likes',
      (who) =>
        request(server)
          .post('/likes')
          .set('Authorization', as(who))
          .send({ targetUserId: id.eve }),
      201,
    ],
    [
      'POST /search/passes',
      (who) =>
        request(server)
          .post('/search/passes')
          .set('Authorization', as(who))
          .send({ targetUserId: id.eve, passType: 'not_interested' }),
      204,
    ],
    [
      'GET /discovery',
      (who) => request(server).get('/discovery').set('Authorization', as(who)),
      200,
    ],
  ];

  const expectBlocked = (res: request.Response) => {
    expect(res.status).toBe(409);
    expect(res.body).toMatchObject({
      statusCode: 409,
      code: 'review_pending',
      error: 'review_pending',
    });
  };
  /** The person got through: the endpoint's own success status, not merely "not 409". */
  const expectOpen = (res: request.Response, status: number) => {
    expect(res.status).toBe(status);
  };
  const expectQueueOpen = (res: request.Response) => expectOpen(res, 200);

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
      // Premium, so the grid, the availability re-check and the likes tab reach the service.
      await request(server)
        .put('/dev/plan-tier')
        .set('Authorization', as(who))
        .send({ planTier: 'premium' })
        .expect(204);
    }
  });

  beforeEach(async () => {
    setSwitch(undefined);
    await newDate();
  });

  afterEach(() => spy?.mockRestore());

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
    await db.query('SELECT 1');
    await app.close();
  });

  describe('switch off (the default): nothing changes', () => {
    it.each(endpoints)(
      '%s answers as before for an unsent review',
      async (_name, call, status) => {
        for (const flag of [undefined, 'false', 'yes']) {
          setSwitch(flag);
          expectOpen(await call('you'), status);
        }
      },
    );

    it('the queue answers the same with and without an ended date', async () => {
      const withDate = await queue('you').expect(200);
      await dates
        .createQueryBuilder()
        .delete()
        .where('id = :dateId', { dateId })
        .execute();
      const clean = await queue('you').expect(200);
      expect(withDate.body.resultsCount).toBe(clean.body.resultsCount);
      expect(withDate.body.profiles).toEqual(clean.body.profiles);
    });
  });

  describe('switch on', () => {
    beforeEach(() => setSwitch('true'));

    it.each(endpoints)(
      '%s refuses an unsent review with 409 review_pending, every time',
      async (_name, call) => {
        for (let i = 0; i < 3; i++) expectBlocked(await call('you'));
      },
    );

    it('blocks the other side of the date by their own row', async () => {
      expectBlocked(await queue('leonie'));
    });

    it('stays blocked however often it is read: no state, no timeout (the date is 90 days old)', async () => {
      for (let i = 0; i < 5; i++) expectBlocked(await queue('you'));
    });

    it('their own send unblocks only them', async () => {
      await send('you').expect(200);
      for (const [, call, status] of endpoints)
        expectOpen(await call('you'), status);
      for (const [, call] of endpoints) expectBlocked(await call('leonie'));
    });

    it("the other person's send does not unblock", async () => {
      await send('leonie').expect(200);
      for (const [, call] of endpoints) expectBlocked(await call('you'));
      for (const [, call, status] of endpoints)
        expectOpen(await call('leonie'), status);
    });

    it('a timed-out date blocks both people', async () => {
      await newDate({
        status: DateStatus.TimedOut,
        endReason: EndReason.TimedOut,
        endedById: null,
      });
      expectBlocked(await queue('you'));
      expectBlocked(await queue('leonie'));
    });

    it('a person with no date at all is not blocked, passes included', async () => {
      expectQueueOpen(await queue('eve'));
      const pass = await request(server)
        .post('/search/passes')
        .set('Authorization', as('eve'))
        .send({ targetUserId: id.leonie, passType: 'not_interested' });
      expectOpen(pass, 204);
    });

    it('is not blocked when the other side cancelled', async () => {
      await newDate({
        status: DateStatus.Cancelled,
        endReason: null,
        endedById: null,
        cancelledById: id.leonie,
        penaltyPoints: 3,
      });
      expectQueueOpen(await queue('you'));
    });

    it('is not blocked when the date ended in the chat', async () => {
      await newDate({
        status: DateStatus.EndedInChat,
        endReason: null,
      });
      expectQueueOpen(await queue('you'));
      expectQueueOpen(await queue('leonie'));
    });

    it('the canceller (you_no_show) is not blocked', async () => {
      await newDate({
        status: DateStatus.Cancelled,
        endReason: null,
        endedById: null,
        cancelledById: id.you,
        penaltyPoints: 3,
      });
      expectQueueOpen(await queue('you'));
    });

    // Reviews 03 and 05 build these; until then they cannot be sent, so they must not block.
    it.each([
      ['the claimed no-show side (Leonie)', EndReason.PartnerNoShow, 'leonie'],
      [
        'the claimed discomfort side (Leonie)',
        EndReason.Uncomfortable,
        'leonie',
      ],
      ['the uncomfortable ender (you)', EndReason.Uncomfortable, 'you'],
    ])('%s is not blocked', async (_name, endReason, who) => {
      await newDate({ endReason });
      expectQueueOpen(await queue(who));
    });
  });
});

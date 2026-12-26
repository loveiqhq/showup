/**
 * The Coordinate chat (Date 02, SHOWUP-194): the chat contract on top of SHOWUP-115's routes --
 * a reason optional (the registry's §40, never the two that open the Date 05 picker), a body
 * required, read receipts on your own messages.
 */
import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import request from 'supertest';
import { In, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import { DateEntity } from './../src/modules/dates/entities/date.entity';
import { DateStatus } from './../src/modules/dates/util/date-lifecycle';
import { Profile } from './../src/modules/profiles/entities/profile.entity';
import { User } from './../src/modules/users/entities/user.entity';

const PHONES = {
  you: '+491701940001',
  leonie: '+491701940002',
};

describe('The Coordinate chat (e2e)', () => {
  let app: INestApplication;
  let server: ReturnType<INestApplication['getHttpServer']>;
  let dates: Repository<DateEntity>;
  const token: Record<string, string> = {};
  const id: Record<string, string> = {};

  const as = (who: keyof typeof PHONES) => `Bearer ${token[who]}`;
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

  /** A date between you and Leonie, `meetInMinutes` from now; one at a time, as the app allows. */
  const makeDate = async (
    meetInMinutes: number,
    status = DateStatus.Confirmed,
  ) => {
    await dates.delete({ userAId: id.you });
    return (
      await dates.save(
        dates.create({
          userAId: id.you,
          userBId: id.leonie,
          scheduledAt: minutesFromNow(meetInMinutes),
          status,
        }),
      )
    ).id;
  };

  const send = (dateId: string, who: keyof typeof PHONES, body: object) =>
    request(server)
      .post(`/dates/${dateId}/chat`)
      .set('Authorization', as(who))
      .send(body);
  const list = (dateId: string, who: keyof typeof PHONES) =>
    request(server)
      .get(`/dates/${dateId}/chat`)
      .set('Authorization', as(who))
      .expect(200);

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
    dates = app.get<Repository<DateEntity>>(getRepositoryToken(DateEntity), {
      strict: false,
    });
    const users = app.get<Repository<User>>(getRepositoryToken(User), {
      strict: false,
    });
    await users.delete({ phone: In(Object.values(PHONES)) });
    await signIn('you');
    await signIn('leonie');
    // The Date read builds the match's card from their profile: without one it finds no date.
    const profiles = app.get<Repository<Profile>>(getRepositoryToken(Profile), {
      strict: false,
    });
    for (const [who, name] of [
      ['you', 'Max'],
      ['leonie', 'Leonie'],
    ] as const) {
      await profiles.save(
        profiles.create({
          userId: id[who],
          displayName: name,
          dateOfBirth: '1996-05-01',
          isVisible: true,
        }),
      );
    }
  });

  afterAll(async () => {
    const users = app.get<Repository<User>>(getRepositoryToken(User), {
      strict: false,
    });
    await dates.delete({ userAId: id.you });
    await users.delete({ phone: In(Object.values(PHONES)) });
    await app.close();
  });

  it('sends a message typed with no chip, listed with no reason', async () => {
    const dateId = await makeDate(60);
    await send(dateId, 'you', { body: 'Hi! Looking forward to it' }).expect(
      201,
    );
    const { body } = await list(dateId, 'you');
    expect(body).toHaveLength(1);
    expect(body[0]).toMatchObject({
      reason: null,
      body: 'Hi! Looking forward to it',
      fromYou: true,
    });
  });

  it('sends a chip message with its §40 reason', async () => {
    const dateId = await makeDate(60);
    const res = await send(dateId, 'you', {
      reason: 'running_late',
      body: 'Running about 10 min late — sorry! Almost there.',
    }).expect(201);
    expect(res.body).toMatchObject({
      reason: 'running_late',
      fromYou: true,
      read: false,
    });
  });

  it('sends a resent message once: the same clientId answers with the first copy (Date 02 J)', async () => {
    const dateId = await makeDate(60);
    const clientId = '6f1c2a52-6a4e-4d8f-9b39-2f4f3b8d1e10';
    const message = { clientId, reason: 'running_late', body: 'Running late' };
    // The first send landed but its answer was lost: the phone shows `Couldn't send` and resends.
    const first = await send(dateId, 'you', message).expect(201);
    const again = await send(dateId, 'you', message).expect(201);
    expect(again.body.id).toBe(first.body.id);
    expect(first.body.clientId).toBe(clientId);

    const theirs = (await list(dateId, 'leonie')).body;
    expect(theirs).toHaveLength(1);
    // Only the sender's own phone matches its outbox against the thread.
    expect(theirs[0].clientId).toBeNull();
    expect((await list(dateId, 'you')).body[0].clientId).toBe(clientId);
  });

  it('keeps messages with different clientIds, and the same clientId from the other person, apart', async () => {
    const dateId = await makeDate(60);
    const clientId = '0b7d4a1e-2c3f-4e5a-8b6c-7d8e9f0a1b2c';
    await send(dateId, 'you', { clientId, body: 'One' }).expect(201);
    await send(dateId, 'you', {
      clientId: '1c8e5b2f-3d4a-4f6b-9c7d-8e9f0a1b2c3d',
      body: 'Two',
    }).expect(201);
    await send(dateId, 'leonie', { clientId, body: 'Mine' }).expect(201);
    await send(dateId, 'you', { body: 'No id' }).expect(201);
    await send(dateId, 'you', { body: 'No id' }).expect(201);
    expect((await list(dateId, 'you')).body).toHaveLength(5);
  });

  it('adds one message when two sends of it arrive at once', async () => {
    const dateId = await makeDate(60);
    const message = {
      clientId: '2d9f6c3a-4e5b-4a7c-8d9e-0f1a2b3c4d5e',
      body: 'Here!',
    };
    const [a, b] = await Promise.all([
      send(dateId, 'you', message),
      send(dateId, 'you', message),
    ]);
    expect([a.status, b.status]).toEqual([201, 201]);
    expect(a.body.id).toBe(b.body.id);
    expect((await list(dateId, 'leonie')).body).toHaveLength(1);
  });

  it('refuses a clientId that is not a UUID', async () => {
    const dateId = await makeDate(60);
    await send(dateId, 'you', { clientId: 'abc', body: 'x' }).expect(400);
  });

  it('refuses the two reasons that open the Date 05 picker', async () => {
    const dateId = await makeDate(60);
    await send(dateId, 'you', { reason: 'change_time', body: 'x' }).expect(400);
    await send(dateId, 'you', { reason: 'change_place', body: 'x' }).expect(
      400,
    );
  });

  it('refuses a message with no body, a blank one, or one over 1000 characters', async () => {
    const dateId = await makeDate(60);
    await send(dateId, 'you', { reason: 'cant_find' }).expect(400);
    await send(dateId, 'you', { reason: 'cant_find', body: '   ' }).expect(400);
    await send(dateId, 'you', { body: 'x'.repeat(1001) }).expect(400);
    await send(dateId, 'you', { body: 'x'.repeat(1000) }).expect(201);
  });

  it('refuses a message before the chat opens at meet − 1:30', async () => {
    const dateId = await makeDate(180);
    const res = await send(dateId, 'you', {
      reason: 'on_my_way',
      body: 'On my way',
    }).expect(400);
    expect(res.body.message).toContain('opens about 90 minutes before');
  });

  it('refuses a message on a date that has ended in the chat', async () => {
    const dateId = await makeDate(60, DateStatus.EndedInChat);
    await send(dateId, 'you', { body: 'Still there?' }).expect(409);
  });

  const getDate = (who: keyof typeof PHONES) =>
    request(server)
      .get('/me/date')
      .query({ tz: 'Europe/Berlin' })
      .set('Authorization', as(who))
      .expect(200);

  it('stamps the tutorial as seen for the caller only (Date 02 A)', async () => {
    const dateId = await makeDate(60);
    expect((await getDate('you')).body.date.chatTutorialSeen).toBe(false);
    await request(server)
      .post(`/dates/${dateId}/chat/tutorial`)
      .set('Authorization', as('you'))
      .expect(204);
    await request(server)
      .post(`/dates/${dateId}/chat/tutorial`)
      .set('Authorization', as('you'))
      .expect(204);
    expect((await getDate('you')).body.date.chatTutorialSeen).toBe(true);
    expect((await getDate('leonie')).body.date.chatTutorialSeen).toBe(false);
  });

  it('shows an unread message with no chip as unread with no reason', async () => {
    await makeDate(60);
    const dateId = (await getDate('you')).body.date.id;
    await send(dateId, 'leonie', { body: 'Hey, almost there' }).expect(201);
    expect((await getDate('you')).body.date.unread).toMatchObject({
      count: 1,
      reason: null,
    });
    expect((await getDate('you')).body.ended).toBeNull();
  });

  it('reads your message as read once the other person has read the chat, and theirs as unread-free', async () => {
    const dateId = await makeDate(60);
    await send(dateId, 'you', {
      reason: 'on_my_way',
      body: 'On my way now — see you in a few!',
    }).expect(201);
    expect((await list(dateId, 'you')).body[0].read).toBe(false);

    await request(server)
      .post(`/dates/${dateId}/chat/read`)
      .set('Authorization', as('leonie'))
      .expect(204);
    expect((await list(dateId, 'you')).body[0].read).toBe(true);

    const theirs = (await list(dateId, 'leonie')).body[0];
    expect(theirs).toMatchObject({ fromYou: false, read: null });
  });

  describe('End the date in the chat is retired (Date 11, SHOWUP-215)', () => {
    it('has no endpoint any more: Call it off together replaced it', async () => {
      const dateId = await makeDate(60);
      await send(dateId, 'you', {
        reason: 'cant_make_it',
        body: 'Sorry, I really cannot.',
      }).expect(201);
      await request(server)
        .post(`/dates/${dateId}/end-in-chat`)
        .set('Authorization', as('you'))
        .expect(404);
      expect((await dates.findOneByOrFail({ id: dateId })).status).toBe(
        DateStatus.Confirmed,
      );
    });
  });
});

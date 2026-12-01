import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import request from 'supertest';
import { DataSource, In, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import { User } from './../src/modules/users/entities/user.entity';

/**
 * Match Mate's ice-breaker list (Date 10, SHOWUP-201) through the real app against a real database:
 * the seeded 40, in id order and `{id, text}` only, the retired row that disappears, and the language
 * fallback. The pure fallback rule is `ice-breaker-text.spec.ts`; the seed itself is
 * `ice-breakers-seed.spec.ts`. Every row the file edits is put back in `afterAll`.
 */
const PHONES = { en: '+491701990001', de: '+491701990002' };

describe('Ice breakers (e2e)', () => {
  let app: INestApplication;
  let server: ReturnType<INestApplication['getHttpServer']>;
  let db: DataSource;
  let users: Repository<User>;
  const token: Record<string, string> = {};
  const id: Record<string, string> = {};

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

  const list = (who: keyof typeof PHONES) =>
    request(server)
      .get('/ice-breakers')
      .set('Authorization', `Bearer ${token[who]}`)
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
    db = app.get(DataSource);
    users = app.get<Repository<User>>(getRepositoryToken(User), {
      strict: false,
    });
    await users.delete({ phone: In(Object.values(PHONES)) });
    await signIn('en');
    await signIn('de');
    await users.update({ id: id.de }, { locale: 'de' });
  });

  afterEach(async () => {
    await db.query(
      `UPDATE ice_breakers SET active = true, text_de = NULL WHERE id IN ('ib_001', 'ib_002')`,
    );
  });

  afterAll(async () => {
    await users.delete({ phone: In(Object.values(PHONES)) });
    await app.close();
  });

  it('refuses a request without a token', async () => {
    await request(server).get('/ice-breakers').expect(401);
  });

  it('gives an en user the 40 seeded questions, ordered by id, as {id, text} only', async () => {
    const { items } = (await list('en')).body;
    expect(items).toHaveLength(40);
    expect(items[0]).toEqual({
      id: 'ib_001',
      text: 'What was the best part of your week so far?',
    });
    const ids = items.map((i: { id: string }) => i.id);
    expect(ids).toEqual([...ids].sort());
    for (const item of items)
      expect(Object.keys(item).sort()).toEqual(['id', 'text']);
  });

  it('drops a question retired with active = false on the next read', async () => {
    await db.query(
      `UPDATE ice_breakers SET active = false WHERE id = 'ib_001'`,
    );
    const { items } = (await list('en')).body;
    expect(items).toHaveLength(39);
    expect(items.map((i: { id: string }) => i.id)).not.toContain('ib_001');
  });

  it('gives a de user the German text where one is set, and English where it is null', async () => {
    await db.query(
      `UPDATE ice_breakers SET text_de = 'Frage auf Deutsch' WHERE id = 'ib_001'`,
    );
    const { items } = (await list('de')).body;
    expect(items[0]).toEqual({ id: 'ib_001', text: 'Frage auf Deutsch' });
    expect(items[1].id).toBe('ib_002');
    expect(items[1].text).toBe((await list('en')).body.items[1].text);
    // An en user still reads English for the same row.
    expect((await list('en')).body.items[0].text).not.toBe('Frage auf Deutsch');
  });
});

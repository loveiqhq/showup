/**
 * SHOWUP-98 — the authorization contract of every HTTP route in the app.
 *
 * Why this file exists: most of the other e2e specs (dates, matching, safety, reports, queue,
 * location-proximity) drive the SERVICES directly via `app.get(SomeService)` rather than sending
 * HTTP requests. That tests the domain logic against a real database, which is valuable, but it
 * bypasses the whole HTTP layer — so a route that is missing `@Public()`-less protection, or an
 * admin route missing `AdminGuard`, is completely invisible to them.
 *
 * Authorization is exactly the kind of rule that must never regress silently, so it gets asserted
 * here route by route:
 *   - every protected route rejects a request with no token (401),
 *   - every /admin route rejects a normal signed-in, non-admin user (403),
 *   - every route marked @Public() is actually reachable (not 404 — i.e. the table below is real).
 *
 * Both guards run before the handler and before the ValidationPipe, so no seed data is needed: a
 * placeholder UUID in the path is enough. That is also what makes the assertions self-checking —
 * a typo in a path returns 404, which is neither 401 nor 403, and the test fails.
 *
 * Adding a route to a controller without adding it here will not fail this suite; the counts at the
 * bottom guard against that by comparing against the router's own registered-route table.
 */

// This spec deliberately fires one request at every route in the application, which is more than
// the 60-per-minute throttle allows and would return 429 instead of 401/403. The limit is raised
// for this process only — throttling itself is not what is under test here. Must be set before the
// application is instantiated, because the config factory reads process.env at module init.
// Restored in afterAll: `maxWorkers: 1` means every e2e file shares one process, so leaving this
// raised would silently change the throttle for whichever spec runs next.
const ORIGINAL_THROTTLE_LIMIT = process.env.THROTTLE_LIMIT;
process.env.THROTTLE_LIMIT = '100000';

import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import request from 'supertest';
import { DataSource, Repository } from 'typeorm';

import { AppModule } from './../src/app.module';
import { User, UserRole } from './../src/modules/users/entities/user.entity';

// A distinct phone from every other e2e spec, so parallel-safe cleanup never fights them.
const PHONE = '+491701234777';

// Stands in for any :id / :userId path parameter. Never resolved — the guard answers first.
const ID = '00000000-0000-4000-8000-000000000000';

// `put` joined the list with the prompt routes (SHOWUP-158): `PUT /me/prompts/{topicId}` is
// idempotent on the topic, which is what makes "Save overwrites" one call rather than two.
type Method = 'get' | 'post' | 'put' | 'patch' | 'delete';
interface Route {
  method: Method;
  path: string;
}

/** The part of the Express router the completeness check reads, narrowed from `any`. */
interface RegisteredRoute {
  path: string;
  methods: Record<string, boolean>;
}
interface RouterStack {
  stack?: Array<{ route?: RegisteredRoute }>;
}

/** Routes that require a valid token. Sourced from the @Controller prefix + method decorator. */
const PROTECTED: Route[] = [
  // ice-breakers.controller.ts
  { method: 'get', path: '/ice-breakers' },
  // account.controller.ts
  { method: 'get', path: '/auth/me' },
  { method: 'post', path: '/account/delete-request' },
  { method: 'post', path: '/account/delete-request/cancel' },
  // auth.controller.ts — the two routes NOT marked @Public(): email is attached to an account that
  // is already signed in, so these legitimately require a token.
  { method: 'post', path: '/auth/email/start' },
  { method: 'post', path: '/auth/email/verify' },
  // check-ins.controller.ts
  { method: 'post', path: '/me/check-ins' },
  { method: 'get', path: '/me/check-ins/active' },
  { method: 'post', path: `/me/check-ins/${ID}/cancel` },
  // The 48hrs Check-In flow (SHOWUP-177).
  { method: 'get', path: '/me/check-in' },
  { method: 'post', path: '/me/check-in/intro-passed' },
  { method: 'put', path: '/me/check-in/answers' },
  { method: 'post', path: '/me/check-in/commit' },
  { method: 'put', path: '/me/filter-settings' },
  // dates.controller.ts — no HTTP coverage anywhere before this file
  { method: 'get', path: '/me/dates' },
  { method: 'post', path: `/dates/${ID}/cancel` },
  { method: 'post', path: `/dates/${ID}/confirm` },
  { method: 'post', path: `/dates/${ID}/no-show` },
  { method: 'get', path: `/dates/${ID}/chat` },
  { method: 'post', path: `/dates/${ID}/chat` },
  // SHOWUP-193 -- the Date screen: the active date and the match's profile are the viewer's own.
  { method: 'post', path: `/dates/${ID}/chat/read` },
  { method: 'get', path: '/me/date' },
  { method: 'get', path: '/me/date/profile' },
  // SHOWUP-194 -- the Coordinate chat: the tutorial flag and the outcome seen (End the date in the chat is retired, Date 11).
  { method: 'post', path: `/dates/${ID}/chat/tutorial` },
  // SHOWUP-215 -- Date 11: ask to call it off together, answer, Match again, and the test match's side.
  { method: 'post', path: `/dates/${ID}/call-off` },
  { method: 'post', path: `/dates/${ID}/call-off/answer` },
  { method: 'post', path: `/dates/${ID}/match-again` },
  { method: 'post', path: '/dev/date/partner-calls-off' },
  { method: 'post', path: '/dev/date/partner-answers-call-off' },
  { method: 'post', path: '/dev/date/call-off/expire' },
  { method: 'post', path: `/dates/${ID}/ended/seen` },
  // SHOWUP-211 -- the test match's I'm here (replaces SHOWUP-195's arrival routes, retired).
  { method: 'post', path: '/dev/date/im-here' },
  // SHOWUP-211 -- Date 03, I'm here: the tap, the caller's own code, the scan, "{name} is here".
  { method: 'post', path: `/dates/${ID}/im-here` },
  { method: 'get', path: `/dates/${ID}/im-here/code` },
  { method: 'post', path: `/dates/${ID}/im-here/scan` },
  { method: 'post', path: `/dates/${ID}/im-here/partner` },
  // SHOWUP-196 -- change meet time: suggest, agree, keep the original (SHOWUP-221), the thread's history, the dev routes.
  { method: 'post', path: `/dates/${ID}/suggestions` },
  { method: 'get', path: `/dates/${ID}/suggestions` },
  { method: 'post', path: `/dates/${ID}/suggestions/${ID}/agree` },
  { method: 'post', path: `/dates/${ID}/suggestions/${ID}/keep` },
  { method: 'post', path: '/dev/date/change' },
  { method: 'post', path: '/dev/date/change/keep' },
  { method: 'post', path: '/dev/date/change/agree' },
  { method: 'post', path: '/dev/date/change/expire' },
  // SHOWUP-197 -- Date 06: end the date, Stay for now, and the test match's end.
  { method: 'post', path: `/dates/${ID}/end` },
  { method: 'post', path: `/dates/${ID}/discomfort` },
  { method: 'post', path: '/dev/date/partner-ends' },
  { method: 'post', path: '/dev/date/partner-cancels' },
  { method: 'post', path: '/dev/date/time-out' },
  { method: 'post', path: '/dev/date/account-gone' },
  // matching.controller.ts — no HTTP coverage anywhere before this file
  { method: 'get', path: '/discovery' },
  { method: 'post', path: '/likes' },
  { method: 'get', path: '/me/matches' },
  // search.controller.ts (SHOWUP-184) -- the Search queue carries other people's profiles, and the
  // dev plan switch is authenticated too: outside production it is a real endpoint, not a public one.
  { method: 'get', path: '/search/queue' },
  { method: 'post', path: '/search/passes' },
  { method: 'post', path: '/me/search-coach/hide' },
  { method: 'get', path: '/me/likes/open-count' },
  { method: 'put', path: '/dev/plan-tier' },
  // SHOWUP-193 -- the Date screen's dev helpers: authenticated, like the plan switch.
  { method: 'post', path: '/dev/date' },
  { method: 'post', path: '/dev/date/message' },
  { method: 'post', path: '/dev/date/end' },
  // SHOWUP-185 / 186 -- who liked the viewer, and what they wrote: authenticated, then Premium.
  { method: 'get', path: '/search/grid' },
  { method: 'post', path: '/search/availability' },
  { method: 'get', path: '/me/likes/received' },
  // notification-preferences.controller.ts
  { method: 'get', path: '/me/notification-preferences' },
  { method: 'patch', path: '/me/notification-preferences' },
  // push-tokens.controller.ts
  { method: 'post', path: '/me/push-tokens' },
  { method: 'delete', path: '/me/push-tokens' },
  // permission-statuses.controller.ts (epic SHOWUP-151) -- the phone's permission statuses.
  { method: 'put', path: '/me/permissions' },
  { method: 'get', path: '/me/permissions' },
  // media.controller.ts (SHOWUP-161) -- the 10-second video and the 15-second voice note.
  //
  // Authenticated like every other /me route, and more obviously than most: these carry a
  // recording of the account holder's face and voice.
  { method: 'post', path: '/me/media' },
  { method: 'get', path: '/me/media' },
  { method: 'delete', path: `/me/media/${ID}` },
  // photos.controller.ts
  { method: 'post', path: '/me/photos' },
  { method: 'get', path: '/me/photos' },
  { method: 'delete', path: `/me/photos/${ID}` },
  { method: 'patch', path: '/me/photos/order' },
  // profiles.controller.ts
  { method: 'get', path: '/me/profile' },
  { method: 'post', path: '/me/profile' },
  { method: 'patch', path: '/me/profile' },
  { method: 'post', path: '/me/profile/verification' },
  // Reads where a half-finished profile left off (flow rule 4a). Authenticated like every other
  // /me route: it names the account's own address and its own progress.
  { method: 'get', path: '/me/profile/progress' },
  // prompts.controller.ts
  { method: 'get', path: '/me/prompts' },
  { method: 'put', path: `/me/prompts/${ID}` },
  { method: 'delete', path: `/me/prompts/${ID}` },
  // safety.controller.ts — no HTTP coverage anywhere before this file
  { method: 'post', path: '/blocks' },
  { method: 'delete', path: `/blocks/${ID}` },
  { method: 'get', path: '/me/blocks' },
  { method: 'post', path: '/reports' },
  { method: 'post', path: '/me/verification' },
  { method: 'get', path: '/me/verification' },
];

/** Routes behind AdminGuard. A normal signed-in user must be refused with 403. */
const ADMIN: Route[] = [
  // profile-admin.controller.ts
  { method: 'patch', path: `/admin/profiles/${ID}/verification` },
  { method: 'patch', path: `/admin/photos/${ID}/moderation` },
  // safety-admin.controller.ts
  { method: 'get', path: '/admin/users' },
  { method: 'get', path: `/admin/users/${ID}/safety` },
  { method: 'patch', path: `/admin/users/${ID}/standing` },
  { method: 'patch', path: `/admin/profiles/${ID}/standing` },
  { method: 'patch', path: `/admin/photos/${ID}/standing` },
  { method: 'get', path: '/admin/reports' },
  { method: 'get', path: `/admin/reports/${ID}` },
  { method: 'patch', path: `/admin/reports/${ID}` },
];

/** Routes marked @Public() — reachable with no token at all. */
const PUBLIC: Route[] = [
  { method: 'get', path: '/health' },
  { method: 'get', path: '/health/ready' },
  { method: 'post', path: '/auth/phone/start' },
  { method: 'post', path: '/auth/phone/verify' },
  { method: 'post', path: '/auth/apple' },
  { method: 'post', path: '/auth/google' },
  { method: 'post', path: '/auth/refresh' },
  { method: 'post', path: '/auth/logout' },
];

describe('API authorization contract (e2e)', () => {
  let app: INestApplication;
  let server: ReturnType<INestApplication['getHttpServer']>;
  let userToken: string;

  const send = (r: Route) => {
    const req = request(server);
    if (r.method === 'get') return req.get(r.path);
    if (r.method === 'post') return req.post(r.path);
    if (r.method === 'patch') return req.patch(r.path);
    // PUT was missing, so every PUT went out as a DELETE: `put /me/prompts/:id` passed only because
    // the same path also has a DELETE route. Found adding the Check-In routes (13 Oct 2026).
    if (r.method === 'put') return req.put(r.path);
    return req.delete(r.path);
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

    // The resend cooldown for one-time codes is stored in the database (60s per phone), so a
    // previous run inside that window would answer 429 here. Clearing it keeps the suite
    // re-runnable back to back.
    await app
      .get(DataSource)
      .query(`DELETE FROM phone_verifications WHERE phone = $1`, [PHONE]);

    const start = await request(server)
      .post('/auth/phone/start')
      .send({ phone: PHONE })
      .expect(200);
    const verify = await request(server)
      .post('/auth/phone/verify')
      .send({ phone: PHONE, code: start.body.devCode })
      .expect(200);
    userToken = verify.body.accessToken;

    // Guarantee this account is NOT an admin, whatever a previous run left behind — otherwise the
    // 403 assertions below would pass for the wrong reason.
    const users = app.get<Repository<User>>(getRepositoryToken(User), {
      strict: false,
    });
    await users.update({ id: verify.body.user.id }, { role: UserRole.User });
  });

  afterAll(async () => {
    await app.close();
    if (ORIGINAL_THROTTLE_LIMIT === undefined) {
      delete process.env.THROTTLE_LIMIT;
    } else {
      process.env.THROTTLE_LIMIT = ORIGINAL_THROTTLE_LIMIT;
    }
  });

  describe('without a token', () => {
    it.each(PROTECTED)('$method $path → 401', async (route) => {
      const res = await send(route);
      expect(res.status).toBe(401);
    });

    it.each(ADMIN)('$method $path → 401', async (route) => {
      const res = await send(route);
      expect(res.status).toBe(401);
    });
  });

  describe('as a signed-in non-admin user', () => {
    it.each(ADMIN)('$method $path → 403', async (route) => {
      const res = await send(route).set('Authorization', `Bearer ${userToken}`);
      expect(res.status).toBe(403);
    });

    it('reaches a normal protected route with the same token, proving it is valid', async () => {
      const res = await request(server)
        .get('/auth/me')
        .set('Authorization', `Bearer ${userToken}`);
      expect(res.status).toBe(200);
    });
  });

  describe('public routes', () => {
    // Asserting "not 404" proves the path in the table is real and the route is registered. A
    // stronger "not 401" cannot be used here: /auth/refresh and /auth/logout are public but
    // legitimately answer 401 from inside the handler when no refresh token is supplied.
    it.each(PUBLIC)('$method $path is registered', async (route) => {
      const res = await send(route);
      expect(res.status).not.toBe(404);
    });

    it('GET /health needs no token', async () => {
      await request(server).get('/health').expect(200);
    });
  });

  it('covers every route the router has registered', () => {
    // Guards against this file silently going stale: any route added to a controller must be
    // classified above. Compares against Express's own route table rather than a hand-kept number.
    const registered = new Set<string>();
    const router = app.getHttpAdapter().getInstance().router as
      | RouterStack
      | undefined;
    for (const layer of router?.stack ?? []) {
      if (!layer.route) continue;
      for (const m of Object.keys(layer.route.methods)) {
        registered.add(`${m.toLowerCase()} ${layer.route.path}`);
      }
    }

    // Normalise the tables back to parameterised paths so they can be compared to the router.
    const classified = new Set(
      [...PROTECTED, ...ADMIN, ...PUBLIC].map(
        (r) => `${r.method} ${r.path.replace(new RegExp(ID, 'g'), ':param')}`,
      ),
    );
    const normalisedRegistered = new Set(
      [...registered].map((r) => r.replace(/:[A-Za-z]+/g, ':param')),
    );

    const missing = [...normalisedRegistered].filter((r) => !classified.has(r));
    expect(missing).toEqual([]);
  });
});

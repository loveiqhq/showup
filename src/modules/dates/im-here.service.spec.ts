import {
  ConflictException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';

import { DateImHere } from './entities/date-im-here.entity';
import { DateEntity } from './entities/date.entity';
import { ImHereService } from './im-here.service';
import { DateStatus } from './util/date-lifecycle';
import { ImHereEntry, ImHereMethod } from './util/im-here';
import { issueImHereCode, readImHereCode } from './util/im-here-code';

/**
 * ImHereService (Date 03, SHOWUP-211; spec R6–R10) with the database replaced by an in-memory table
 * that answers the service's own SQL. The statements themselves run against Postgres in
 * test/im-here.e2e-spec.ts; here every rule, refusal and "a fact stands" case is proven.
 */
const A = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const B = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const STRANGER = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
const DATE_ID = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
const OTHER_DATE = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
const VENUE = 'ffffffff-ffff-4fff-8fff-ffffffffffff';
const SECRET = 'unit-test-im-here-secret-0123456789abcdef';
const MEET = new Date('2026-12-08T19:00:00Z');
const t = (hms: string) => new Date(`2026-12-08T${hms}Z`);

interface StoredRow {
  dateId: string;
  userId: string;
  method: ImHereMethod;
  met: boolean;
  lng?: number;
  lat?: number;
  accuracyM?: number | null;
  codeId?: string | null;
  confirmedById?: string | null;
  createdAt: Date;
}

function setup(
  opts: {
    status?: DateStatus;
    venueId?: string | null;
    metres?: number | null;
    rows?: StoredRow[];
    iceBreakers?: string[];
    announceFails?: boolean;
  } = {},
) {
  const date = {
    id: DATE_ID,
    userAId: A,
    userBId: B,
    scheduledAt: MEET,
    status: opts.status ?? DateStatus.Confirmed,
    venueId: opts.venueId === undefined ? VENUE : opts.venueId,
  } as DateEntity;
  const table: StoredRow[] = [...(opts.rows ?? [])];
  const locks: unknown[] = [];
  const sql: string[] = [];
  let inTransaction = false;
  const writesOutside: string[] = [];

  const query = jest.fn((text: string, params: unknown[] = []) => {
    sql.push(text);
    if (text.includes('ST_Distance')) {
      if (opts.metres === null) return Promise.resolve([]);
      return Promise.resolve([{ metres: String(opts.metres ?? 12) }]);
    }
    if (!inTransaction) writesOutside.push(text);
    if (text.includes('INSERT INTO "date_im_here"')) {
      const [dateId, userId] = params as [string, string];
      if (table.some((r) => r.dateId === dateId && r.userId === userId)) {
        return Promise.resolve([]);
      }
      if (text.includes("'gps'")) {
        const [, , lng, lat, accuracyM, now] = params as [
          string,
          string,
          number,
          number,
          number | null,
          Date,
        ];
        table.push({
          dateId,
          userId,
          method: ImHereMethod.Gps,
          met: false,
          lng,
          lat,
          accuracyM,
          createdAt: now,
        });
      } else {
        const [, , method, codeId, confirmedById, now] = params as [
          string,
          string,
          ImHereMethod,
          string | null,
          string | null,
          Date,
        ];
        table.push({
          dateId,
          userId,
          method,
          met: true,
          codeId,
          confirmedById,
          createdAt: now,
        });
      }
      return Promise.resolve([{ user_id: userId }]);
    }
    if (text.includes('UPDATE "date_im_here" SET "met" = true')) {
      const changed = table.filter((r) => r.dateId === params[0] && !r.met);
      for (const r of changed) r.met = true;
      return Promise.resolve([
        changed.map((r) => ({ user_id: r.userId })),
        changed.length,
      ]);
    }
    return Promise.reject(new Error(`unexpected SQL: ${text}`));
  });

  const pick = (r: StoredRow) => ({
    userId: r.userId,
    met: r.met,
    createdAt: r.createdAt,
  });
  const em = {
    findOne: jest.fn((entity: unknown, o: { lock?: unknown }) => {
      expect(entity).toBe(DateEntity);
      locks.push(o.lock);
      return Promise.resolve(date);
    }),
    exists: jest.fn(
      (entity: unknown, o: { where: { dateId: string; userId: string } }) => {
        expect(entity).toBe(DateImHere);
        return Promise.resolve(
          table.some(
            (r) => r.dateId === o.where.dateId && r.userId === o.where.userId,
          ),
        );
      },
    ),
    find: jest.fn((entity: unknown, o: { where: { dateId?: string } }) => {
      if (entity === DateImHere) {
        return Promise.resolve(
          table.filter((r) => r.dateId === o.where.dateId).map(pick),
        );
      }
      return Promise.resolve(
        (opts.iceBreakers ?? ['ib_001', 'ib_002', 'ib_003']).map((id) => ({
          id,
        })),
      );
    }),
    query,
  };
  const transaction = jest.fn(async (cb: (e: unknown) => unknown) => {
    inTransaction = true;
    try {
      return await cb(em);
    } finally {
      inTransaction = false;
    }
  });
  const dates = { findOne: jest.fn().mockResolvedValue(date) };
  const rows = {
    find: jest.fn((o: { where: { dateId: string } }) =>
      Promise.resolve(
        table.filter((r) => r.dateId === o.where.dateId).map(pick),
      ),
    ),
  };
  const iceBreakers = {
    find: jest.fn(() =>
      Promise.resolve(
        (opts.iceBreakers ?? ['ib_001', 'ib_002', 'ib_003']).map((id) => ({
          id,
        })),
      ),
    ),
  };
  const config = {
    get: jest.fn((key: string) =>
      key === 'IM_HERE_CODE_SECRET' ? SECRET : 'test',
    ),
  };
  // The event and the push after a write (ImHereAnnouncer), recorded with whether the write's
  // transaction was still open when they were asked for.
  const announced: Array<{ inTransaction: boolean; a: unknown }> = [];
  const announcer = {
    announce: jest.fn((a: unknown) => {
      announced.push({ inTransaction, a });
      return opts.announceFails
        ? Promise.reject(new Error('push down'))
        : Promise.resolve();
    }),
  };
  const service = new ImHereService(
    { transaction } as never,
    dates as never,
    rows as never,
    iceBreakers as never,
    config as never,
    announcer as never,
  );
  return {
    service,
    announcer,
    announced,
    table,
    locks,
    sql,
    writesOutside,
    dates,
    rows,
    transaction,
  };
}

const tapBody = (over: Partial<Record<string, unknown>> = {}) =>
  ({
    latitude: 52.5186,
    longitude: 13.3761,
    accuracyM: 8,
    entry: ImHereEntry.DateScreen,
    clientTime: t('19:00:00').toISOString(),
    clientId: '3f2b0c1e-9a4d-4e5f-8a6b-7c8d9e0f1a2b',
    ...over,
  }) as never;

const gpsRow = (userId: string, met = false): StoredRow => ({
  dateId: DATE_ID,
  userId,
  method: ImHereMethod.Gps,
  met,
  lng: 13.3761,
  lat: 52.5186,
  createdAt: t('18:55:00'),
});

const codeOf = (userId: string, dateId = DATE_ID, expiresAt = t('21:00:00')) =>
  issueImHereCode({ dateId, userId, expiresAt }, SECRET);

/** The 409 body `code` of a refusal, or a failure when it is not one. */
async function refusal(p: Promise<unknown>): Promise<string> {
  try {
    await p;
  } catch (error) {
    expect(error).toBeInstanceOf(ConflictException);
    const body = (error as ConflictException).getResponse() as {
      code: string;
      statusCode: number;
      error: string;
    };
    expect(body.statusCode).toBe(409);
    expect(body.error).toBe(body.code);
    return body.code;
  }
  throw new Error('expected a refusal');
}

const LEAKS = [
  'latitude',
  'longitude',
  '52.5',
  '13.37',
  'accuracy',
  'distance',
  'metres',
  'method',
  'gps',
  'codeId',
  'confirmedBy',
  A,
  B,
];
const expectNoLeak = (value: unknown) => {
  const json = JSON.stringify(value);
  for (const banned of LEAKS) expect(json).not.toContain(banned);
};

describe('ImHereService.tap (the GPS I’m here)', () => {
  it('stores a gps fact inside the window within 50 m, under the date lock', async () => {
    const s = setup({ metres: 49.9 });
    const out = await s.service.tap(DATE_ID, A, tapBody(), t('19:00:00'));
    expect(out.stored).toEqual([{ userId: A, method: ImHereMethod.Gps }]);
    expect(out.metSet).toBe(false);
    expect(out.imHere).toEqual({
      state: 'you',
      met: false,
      window: 'open',
      opensAt: '2026-12-08T18:50:00.000Z',
      closesAt: '2026-12-08T19:30:00.000Z',
      partnerHere: false,
      partnerHereAt: null,
      iceBreakerId: null,
    });
    expect(s.table).toHaveLength(1);
    expect(s.table[0]).toMatchObject({
      userId: A,
      method: ImHereMethod.Gps,
      met: false,
      lng: 13.3761,
      lat: 52.5186,
      accuracyM: 8,
      createdAt: t('19:00:00'),
    });
    expect(s.locks).toEqual([{ mode: 'pessimistic_write' }]);
    expect(s.writesOutside).toEqual([]);
    expectNoLeak(out.imHere);
  });

  it('stores exactly at 50 m and at the window edges', async () => {
    for (const now of ['18:50:00', '19:30:00']) {
      const s = setup({ metres: 50 });
      const out = await s.service.tap(
        DATE_ID,
        A,
        tapBody({ clientTime: t(now).toISOString() }),
        t(now),
      );
      expect(out.stored).toHaveLength(1);
    }
  });

  it('counts a tap at 19:29:59 that reaches the server at 19:30:01', async () => {
    const s = setup();
    const out = await s.service.tap(
      DATE_ID,
      A,
      tapBody({ clientTime: t('19:29:59').toISOString() }),
      t('19:30:01'),
    );
    expect(out.imHere.state).toBe('you');
    expect(out.imHere.window).toBe('closed');
  });

  it.each([
    ['18:49:59', '18:49:59', 'before the window'],
    ['19:30:01', '19:30:01', 'after the window'],
    ['19:29:00', '19:31:30', 'a client clock 150 s off is ignored'],
    ['19:30:00', '19:31:01', 'a client clock 61 s off is ignored'],
    [
      '18:49:59',
      '18:50:30',
      'a trusted client time before the window, server inside',
    ],
    [
      '19:30:20',
      '19:29:50',
      'a trusted client time after the window, server inside',
    ],
  ])(
    'refuses outside_window (client %s, server %s: %s) and stores nothing',
    async (client, server) => {
      const s = setup();
      const code = await refusal(
        s.service.tap(
          DATE_ID,
          A,
          tapBody({ clientTime: t(client).toISOString() }),
          t(server),
        ),
      );
      expect(code).toBe('outside_window');
      expect(s.table).toEqual([]);
    },
  );

  it.each<[number | null, string]>([
    [50.1, 'more than 50 m'],
    [5000, 'far away'],
    [null, 'a venue row that is gone'],
  ])('refuses too_far (%s: %s) and stores nothing', async (metres) => {
    const s = setup({ metres });
    expect(
      await refusal(s.service.tap(DATE_ID, A, tapBody(), t('19:00:00'))),
    ).toBe('too_far');
    expect(s.table).toEqual([]);
  });

  it.each([
    [1500, 0],
    [100.1, 10],
    [2000, 5000],
  ])(
    'refuses inaccurate (accuracy %s m, %s m away) and stores nothing',
    async (accuracyM, metres) => {
      const s = setup({ metres });
      expect(
        await refusal(
          s.service.tap(DATE_ID, A, tapBody({ accuracyM }), t('19:00:00')),
        ),
      ).toBe('inaccurate');
      expect(s.table).toEqual([]);
    },
  );

  it('stores a fix of exactly 100 m accuracy, and one with no accuracy', async () => {
    for (const accuracyM of [100, undefined]) {
      const s = setup({ metres: 10 });
      const out = await s.service.tap(
        DATE_ID,
        A,
        tapBody({ accuracyM }),
        t('19:00:00'),
      );
      expect(out.imHere.state).toBe('you');
      expect(s.table).toHaveLength(1);
    }
  });

  it('refuses too_far when the date has no meeting point to measure from', async () => {
    const s = setup({ venueId: null });
    expect(
      await refusal(s.service.tap(DATE_ID, A, tapBody(), t('19:00:00'))),
    ).toBe('too_far');
    expect(s.sql.some((q) => q.includes('ST_Distance'))).toBe(false);
    expect(s.table).toEqual([]);
  });

  it.each([
    [DateStatus.Ended, '19:00:00'],
    [DateStatus.Cancelled, '19:00:00'],
    [DateStatus.TimedOut, '19:00:00'],
    [DateStatus.Confirmed, '21:00:00'],
  ])(
    'refuses not_active (%s at %s) and stores nothing',
    async (status, now) => {
      const s = setup({ status });
      expect(
        await refusal(
          s.service.tap(
            DATE_ID,
            A,
            tapBody({ clientTime: t(now).toISOString() }),
            t(now),
          ),
        ),
      ).toBe('not_active');
      expect(s.table).toEqual([]);
    },
  );

  it('a second tap is idempotent: the stored state, nothing written, nothing re-checked', async () => {
    const s = setup({ rows: [gpsRow(A)], metres: 5000 });
    const out = await s.service.tap(DATE_ID, A, tapBody(), t('19:20:00'));
    expect(out.stored).toEqual([]);
    expect(out.imHere.state).toBe('you');
    expect(s.table).toHaveLength(1);
    expect(s.sql.some((q) => q.includes('INSERT'))).toBe(false);
    expect(s.sql.some((q) => q.includes('ST_Distance'))).toBe(false);
  });

  it('a repeat after the window closed still answers the stored state', async () => {
    const s = setup({ rows: [gpsRow(A)] });
    const out = await s.service.tap(
      DATE_ID,
      A,
      tapBody({ clientTime: t('19:45:00').toISOString() }),
      t('19:45:00'),
    );
    expect(out.imHere.state).toBe('you');
    expect(out.stored).toEqual([]);
  });

  it('a person confirmed by a scan or by J who taps answers their stored state, unchanged', async () => {
    const scanned: StoredRow = {
      ...gpsRow(A, true),
      method: ImHereMethod.Partner,
      confirmedById: B,
    };
    const s = setup({ rows: [scanned, gpsRow(B, true)] });
    const out = await s.service.tap(DATE_ID, A, tapBody(), t('19:00:00'));
    expect(out.imHere).toMatchObject({ state: 'both', met: true });
    expect(s.table[0].method).toBe(ImHereMethod.Partner);
  });

  it('both by GPS: both stored, met stays false, each gets a different ice breaker', async () => {
    const s = setup({ rows: [gpsRow(B)] });
    const out = await s.service.tap(DATE_ID, A, tapBody(), t('19:00:00'));
    expect(out.imHere.state).toBe('both');
    expect(out.imHere.met).toBe(false);
    expect(out.imHere.partnerHere).toBe(true);
    expect(out.imHere.iceBreakerId).not.toBeNull();
    const forB = await s.service.blockFor(
      { id: DATE_ID, userAId: A, userBId: B, scheduledAt: MEET } as DateEntity,
      B,
      t('19:00:00'),
    );
    expect(forB.iceBreakerId).not.toBeNull();
    expect(forB.iceBreakerId).not.toBe(out.imHere.iceBreakerId);
  });

  it('404 for an unknown date and 403 for a stranger, before any lock', async () => {
    const s = setup();
    s.dates.findOne.mockResolvedValueOnce(null);
    await expect(s.service.tap(DATE_ID, A, tapBody())).rejects.toBeInstanceOf(
      NotFoundException,
    );
    await expect(
      s.service.tap(DATE_ID, STRANGER, tapBody()),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(s.transaction).not.toHaveBeenCalled();
  });
});

describe('ImHereService.code', () => {
  it('issues the caller’s own code until the date’s end, holding no location', async () => {
    const s = setup();
    const out = await s.service.code(DATE_ID, A, t('19:00:00'));
    expect(out.expiresAt).toBe('2026-12-08T21:00:00.000Z');
    const read = readImHereCode(out.code, SECRET, t('19:00:00'));
    expect(read).toMatchObject({
      ok: true,
      claims: { dateId: DATE_ID, userId: A },
    });
    expect(JSON.stringify(out)).not.toMatch(/52\.5|13\.37|latitude/);
  });

  it('answers the expiry in whole seconds, as the code holds it', async () => {
    const s = setup();
    s.dates.findOne.mockResolvedValueOnce({
      id: DATE_ID,
      userAId: A,
      userBId: B,
      scheduledAt: new Date('2026-12-08T19:00:00.750Z'),
      status: DateStatus.Confirmed,
    });
    const out = await s.service.code(DATE_ID, A, t('19:00:00'));
    expect(out.expiresAt).toBe('2026-12-08T21:00:00.000Z');
    const read = readImHereCode(out.code, SECRET, t('19:00:00'));
    expect(read.ok && read.claims.expiresAt.toISOString()).toBe(out.expiresAt);
  });

  it('refuses outside_window before meet − 10; open from 18:50:00 and after + 30 until the end', async () => {
    const s = setup();
    expect(await refusal(s.service.code(DATE_ID, A, t('18:49:59')))).toBe(
      'outside_window',
    );
    expect(await refusal(s.service.code(DATE_ID, A, t('12:00:00')))).toBe(
      'outside_window',
    );
    for (const hms of ['18:50:00', '19:30:01', '20:59:59']) {
      const out = await s.service.code(DATE_ID, A, t(hms));
      expect(readImHereCode(out.code, SECRET, t(hms)).ok).toBe(true);
    }
  });

  it('refuses not_active for a date that is over', async () => {
    const ended = setup({ status: DateStatus.Ended });
    expect(await refusal(ended.service.code(DATE_ID, A, t('19:00:00')))).toBe(
      'not_active',
    );
    const late = setup();
    expect(await refusal(late.service.code(DATE_ID, A, t('21:00:00')))).toBe(
      'not_active',
    );
  });

  it('403 for a stranger', async () => {
    const s = setup();
    await expect(s.service.code(DATE_ID, STRANGER)).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });
});

describe('ImHereService.scan', () => {
  it('a valid scan of the other person’s code stores both as scan and sets met', async () => {
    const s = setup();
    const out = await s.service.scan(
      DATE_ID,
      A,
      { code: codeOf(B) },
      t('19:05:00'),
    );
    expect(out.stored).toEqual([
      { userId: A, method: ImHereMethod.Scan },
      { userId: B, method: ImHereMethod.Scan },
    ]);
    expect(out.metSet).toBe(false); // both rows were inserted met already
    expect(out.imHere).toMatchObject({
      state: 'both',
      met: true,
      partnerHere: true,
    });
    expect(out.imHere.iceBreakerId).not.toBeNull();
    expect(s.table.every((r) => r.met && r.method === ImHereMethod.Scan)).toBe(
      true,
    );
    const ids = s.table.map((r) => r.codeId);
    expect(ids[0]).toMatch(/^[0-9a-f]{32}$/);
    expect(ids[0]).toBe(ids[1]);
    expect(s.locks).toEqual([{ mode: 'pessimistic_write' }]);
    expect(s.writesOutside).toEqual([]);
    expectNoLeak(out.imHere);
  });

  it('never rewrites a stored fact: a GPS scanner keeps gps, and only gains met', async () => {
    const s = setup({ rows: [gpsRow(A)] });
    const out = await s.service.scan(
      DATE_ID,
      A,
      { code: codeOf(B) },
      t('19:05:00'),
    );
    expect(out.stored).toEqual([{ userId: B, method: ImHereMethod.Scan }]);
    expect(out.metSet).toBe(true);
    const a = s.table.find((r) => r.userId === A)!;
    expect(a).toMatchObject({
      method: ImHereMethod.Gps,
      met: true,
      lng: 13.3761,
      createdAt: t('18:55:00'),
    });
  });

  it('never rewrites the scanned person’s stored GPS fact', async () => {
    const s = setup({ rows: [gpsRow(B)] });
    const out = await s.service.scan(
      DATE_ID,
      A,
      { code: codeOf(B) },
      t('19:05:00'),
    );
    expect(out.stored).toEqual([{ userId: A, method: ImHereMethod.Scan }]);
    const b = s.table.find((r) => r.userId === B)!;
    expect(b).toMatchObject({ method: ImHereMethod.Gps, met: true });
    expect(b.codeId).toBeUndefined();
  });

  it('works after + 30 until the date ends', async () => {
    const s = setup();
    const out = await s.service.scan(
      DATE_ID,
      A,
      { code: codeOf(B) },
      t('20:59:00'),
    );
    expect(out.imHere).toMatchObject({ state: 'both', met: true });
    expect(out.imHere.window).toBe('closed');
  });

  it('tolerates whitespace around a scanned code', async () => {
    const s = setup();
    const out = await s.service.scan(
      DATE_ID,
      A,
      { code: ` ${codeOf(B)}\n` },
      t('19:05:00'),
    );
    expect(out.imHere.state).toBe('both');
  });

  it('a repeat is idempotent: nothing stored, nothing changed', async () => {
    const s = setup();
    await s.service.scan(DATE_ID, A, { code: codeOf(B) }, t('19:05:00'));
    const again = await s.service.scan(
      DATE_ID,
      A,
      { code: codeOf(B) },
      t('19:06:00'),
    );
    expect(again.stored).toEqual([]);
    expect(again.metSet).toBe(false);
    expect(s.table).toHaveLength(2);
  });

  it.each([
    ['the caller’s own code', () => codeOf(A)],
    ['another date’s code', () => codeOf(B, OTHER_DATE)],
    ['a stranger’s code for this date', () => codeOf(STRANGER)],
    ['an expired code', () => codeOf(B, DATE_ID, t('19:04:00'))],
    [
      'a code signed with another secret',
      () =>
        issueImHereCode(
          { dateId: DATE_ID, userId: B, expiresAt: t('21:00:00') },
          'not-the-server-secret-0123456789abcdefgh',
        ),
    ],
    ['an unreadable code', () => 'not a code'],
    ['an empty code', () => ''],
    [
      'a tampered code',
      () => `${codeOf(B).slice(0, 40)}A${codeOf(B).slice(41)}`,
    ],
  ])('refuses bad_code for %s and stores nothing', async (_, code) => {
    const s = setup({ rows: [gpsRow(A)] });
    expect(
      await refusal(
        s.service.scan(DATE_ID, A, { code: code() }, t('19:05:00')),
      ),
    ).toBe('bad_code');
    expect(s.table).toHaveLength(1);
    expect(s.table[0].met).toBe(false);
  });

  it('refuses outside_window before meet − 10, and not_active once over', async () => {
    const early = setup();
    expect(
      await refusal(
        early.service.scan(DATE_ID, A, { code: codeOf(B) }, t('18:49:59')),
      ),
    ).toBe('outside_window');
    const ended = setup({ status: DateStatus.Ended });
    expect(
      await refusal(
        ended.service.scan(DATE_ID, A, { code: codeOf(B) }, t('19:05:00')),
      ),
    ).toBe('not_active');
    expect(early.table).toEqual([]);
    expect(ended.table).toEqual([]);
  });
});

describe('ImHereService.confirmPartner ("{name} is here")', () => {
  it('needs the caller’s own I’m here first: not_yet_here, nothing stored', async () => {
    const s = setup();
    expect(
      await refusal(s.service.confirmPartner(DATE_ID, A, t('19:05:00'))),
    ).toBe('not_yet_here');
    expect(s.table).toEqual([]);
  });

  it('stores the other person as partner, confirmed by the caller, and both met', async () => {
    const s = setup({ rows: [gpsRow(A)] });
    const out = await s.service.confirmPartner(DATE_ID, A, t('19:05:00'));
    expect(out.stored).toEqual([{ userId: B, method: ImHereMethod.Partner }]);
    expect(out.metSet).toBe(true);
    expect(out.imHere).toMatchObject({
      state: 'both',
      met: true,
      partnerHere: true,
      partnerHereAt: '2026-12-08T19:05:00.000Z',
    });
    expect(s.table.find((r) => r.userId === B)).toMatchObject({
      method: ImHereMethod.Partner,
      confirmedById: A,
      met: true,
    });
    expect(s.table.find((r) => r.userId === A)).toMatchObject({
      method: ImHereMethod.Gps,
      met: true,
    });
    expect(s.locks).toEqual([{ mode: 'pessimistic_write' }]);
    expectNoLeak(out.imHere);
  });

  it('never rewrites the other person’s stored fact', async () => {
    const s = setup({ rows: [gpsRow(A), gpsRow(B)] });
    const out = await s.service.confirmPartner(DATE_ID, A, t('19:05:00'));
    expect(out.stored).toEqual([]);
    expect(s.table.find((r) => r.userId === B)).toMatchObject({
      method: ImHereMethod.Gps,
      met: true,
    });
  });

  it('stays possible after + 30, and a repeat changes nothing', async () => {
    const s = setup({ rows: [gpsRow(A)] });
    await s.service.confirmPartner(DATE_ID, A, t('19:45:00'));
    const again = await s.service.confirmPartner(DATE_ID, A, t('19:46:00'));
    expect(again.stored).toEqual([]);
    expect(again.metSet).toBe(false);
    expect(s.table).toHaveLength(2);
  });

  it('refuses not_active once the date is over', async () => {
    const s = setup({ status: DateStatus.Ended, rows: [gpsRow(A)] });
    expect(
      await refusal(s.service.confirmPartner(DATE_ID, A, t('19:05:00'))),
    ).toBe('not_active');
    expect(s.table).toHaveLength(1);
  });
});

describe('after a write: the event and the push (R11, R12), on the outcome, after the commit', () => {
  it('a stored GPS tap announces the locked date, the caller, the stored fact, the block and the entry', async () => {
    const s = setup();
    const out = await s.service.tap(
      DATE_ID,
      A,
      tapBody({ entry: ImHereEntry.ChatChip }),
      t('19:00:00'),
    );
    expect(s.announcer.announce).toHaveBeenCalledTimes(1);
    expect(s.announced[0].inTransaction).toBe(false);
    expect(s.announced[0].a).toEqual({
      date: expect.objectContaining({
        id: DATE_ID,
        userAId: A,
        userBId: B,
        scheduledAt: MEET,
      }),
      callerId: A,
      stored: [{ userId: A, method: ImHereMethod.Gps }],
      imHere: out.imHere,
      entry: ImHereEntry.ChatChip,
      now: t('19:00:00'),
    });
  });

  it('a scan announces both stored people with no entry; a confirm the confirmed person', async () => {
    const s = setup();
    await s.service.scan(DATE_ID, B, { code: codeOf(A) }, t('19:05:00'));
    expect(s.announced[0].a).toMatchObject({
      callerId: B,
      stored: [
        { userId: B, method: ImHereMethod.Scan },
        { userId: A, method: ImHereMethod.Scan },
      ],
      entry: null,
    });

    const c = setup({ rows: [gpsRow(A)] });
    await c.service.confirmPartner(DATE_ID, A, t('19:05:00'));
    expect(c.announced[0].a).toMatchObject({
      callerId: A,
      stored: [{ userId: B, method: ImHereMethod.Partner }],
      entry: null,
    });
    expect(c.announced[0].inTransaction).toBe(false);
  });

  it('a repeat announces nothing stored (so no event and no push go out)', async () => {
    const s = setup({ rows: [gpsRow(A)] });
    await s.service.tap(DATE_ID, A, tapBody(), t('19:00:00'));
    expect(s.announced[0].a).toMatchObject({ stored: [] });
  });

  it('a refusal announces nothing', async () => {
    const s = setup({ metres: 50.1 });
    await expect(
      s.service.tap(DATE_ID, A, tapBody(), t('19:00:00')),
    ).rejects.toBeInstanceOf(ConflictException);
    const n = setup();
    await expect(
      n.service.scan(DATE_ID, B, { code: codeOf(B) }, t('19:05:00')),
    ).rejects.toBeInstanceOf(ConflictException);
    expect(s.announcer.announce).not.toHaveBeenCalled();
    expect(n.announcer.announce).not.toHaveBeenCalled();
  });

  it('a failed push never fails the write: the stored state is answered', async () => {
    const s = setup({ announceFails: true });
    const out = await s.service.tap(DATE_ID, A, tapBody(), t('19:00:00'));
    expect(out.imHere.state).toBe('you');
    expect(s.table).toHaveLength(1);
    const c = setup({ rows: [gpsRow(A)], announceFails: true });
    await expect(
      c.service.confirmPartner(DATE_ID, A, t('19:05:00')),
    ).resolves.toMatchObject({ imHere: { state: 'both', met: true } });
    const sc = setup({ announceFails: true });
    await expect(
      sc.service.scan(DATE_ID, B, { code: codeOf(A) }, t('19:05:00')),
    ).resolves.toMatchObject({ imHere: { state: 'both' } });
  });
});

describe('ImHereService.blockFor (the payload block)', () => {
  const date = {
    id: DATE_ID,
    userAId: A,
    userBId: B,
    scheduledAt: MEET,
  } as DateEntity;

  it('none, with the partner here since their stored time, reads no ice breakers', async () => {
    const s = setup({ rows: [gpsRow(B)] });
    const block = await s.service.blockFor(date, A, t('19:00:00'));
    expect(block).toMatchObject({
      state: 'none',
      partnerHere: true,
      partnerHereAt: '2026-12-08T18:55:00.000Z',
      iceBreakerId: null,
    });
    const own = await s.service.blockFor(date, B, t('19:00:00'));
    expect(own).toMatchObject({
      state: 'you',
      partnerHere: false,
      partnerHereAt: null,
    });
  });

  it('both, with fewer than two questions active: no ice breaker', async () => {
    const s = setup({
      rows: [gpsRow(A, true), gpsRow(B, true)],
      iceBreakers: ['ib_001'],
    });
    const block = await s.service.blockFor(date, A, t('19:00:00'));
    expect(block.state).toBe('both');
    expect(block.iceBreakerId).toBeNull();
  });

  it('carries nothing but the R5 keys', async () => {
    const s = setup({ rows: [gpsRow(A, true), gpsRow(B, true)] });
    const block = await s.service.blockFor(date, A, t('19:00:00'));
    expect(Object.keys(block).sort()).toEqual([
      'closesAt',
      'iceBreakerId',
      'met',
      'opensAt',
      'partnerHere',
      'partnerHereAt',
      'state',
      'window',
    ]);
    expectNoLeak(block);
  });
});

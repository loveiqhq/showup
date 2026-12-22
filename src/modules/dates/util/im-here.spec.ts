import { readFileSync } from 'fs';
import { join } from 'path';

import { haversineMeters } from '../../location/location.geo';
import { DateStatus } from './date-lifecycle';
import {
  CLIENT_CLOCK_TOLERANCE_MS,
  confirmedFacts,
  dateEndsAt,
  iceBreakerPair,
  imHereActive,
  ImHereEntry,
  ImHereMethod,
  imHereStateOf,
  imHereWindow,
  isInWindow,
  REACH_METRES,
  scanOpen,
  tapInWindow,
  toImHere,
  trustedClientTime,
  windowStateAt,
  withinReach,
  ACCURACY_LIMIT_METRES,
  gpsRefusal,
} from './im-here';

/**
 * The pure rules of I'm here (Date 03, SHOWUP-211; spec R5, R7, R9, R10). The sample date is the
 * ticket's: meet 19:00, window 18:50 – 19:30.
 */
const MEET = new Date('2026-12-08T19:00:00Z');
const t = (hms: string) => new Date(`2026-12-08T${hms}Z`);
const secs = (d: Date, s: number) => new Date(d.getTime() + s * 1000);

describe('imHereWindow', () => {
  it('opens at meet − 10 and closes at meet + 30', () => {
    const w = imHereWindow(MEET);
    expect(w.opensAt.toISOString()).toBe('2026-12-08T18:50:00.000Z');
    expect(w.closesAt.toISOString()).toBe('2026-12-08T19:30:00.000Z');
  });

  it('moves with the latest agreed meet time', () => {
    const w = imHereWindow(new Date('2026-12-08T20:15:00Z'));
    expect(w.opensAt.toISOString()).toBe('2026-12-08T20:05:00.000Z');
    expect(w.closesAt.toISOString()).toBe('2026-12-08T20:45:00.000Z');
  });
});

describe('isInWindow and windowStateAt (both edges inclusive)', () => {
  it.each([
    ['18:00:00', false, 'before'],
    ['18:49:59', false, 'before'],
    ['18:50:00', true, 'open'],
    ['19:00:00', true, 'open'],
    ['19:30:00', true, 'open'],
    ['19:30:01', false, 'closed'],
    ['21:00:00', false, 'closed'],
  ])('%s → in window %s, state %s', (hms, inside, state) => {
    expect(isInWindow(MEET, t(hms))).toBe(inside);
    expect(windowStateAt(MEET, t(hms))).toBe(state);
  });

  it('one millisecond past 19:30:00 is closed', () => {
    const after = new Date(t('19:30:00').getTime() + 1);
    expect(isInWindow(MEET, after)).toBe(false);
    expect(windowStateAt(MEET, after)).toBe('closed');
  });
});

describe('trustedClientTime (the 60 s rule)', () => {
  const server = t('19:00:00');

  it.each([
    [0, true],
    [59, true],
    [60, true],
    [-60, true],
    [61, false],
    [-61, false],
    [3600, false],
  ])('a client clock %i s off is trusted: %s', (offset, trusted) => {
    const client = secs(server, offset);
    expect(trustedClientTime(client, server)).toEqual(trusted ? client : null);
  });

  it('exactly the tolerance is still trusted, one ms more is not', () => {
    const edge = new Date(server.getTime() + CLIENT_CLOCK_TOLERANCE_MS);
    expect(trustedClientTime(edge, server)).toEqual(edge);
    const past = new Date(edge.getTime() + 1);
    expect(trustedClientTime(past, server)).toBeNull();
  });

  it('no client time, or an invalid one, is never trusted', () => {
    expect(trustedClientTime(null, server)).toBeNull();
    expect(trustedClientTime(undefined, server)).toBeNull();
    expect(trustedClientTime(new Date('nope'), server)).toBeNull();
  });
});

/**
 * Spec §4.1: the window edges with a 60 s client skew. The 60 s rule picks the tap's ONE time: the
 * client's when within 60 s of the server's, otherwise the server's. That time alone is tested
 * against the window; the server's clock is never a second chance for a trusted client time.
 */
describe('tapInWindow (window × skew table)', () => {
  it.each([
    // client       server        counts  why
    ['18:49:59', '18:49:59', false, 'both before the window'],
    ['18:50:00', '18:50:00', true, 'both on the opening edge'],
    ['19:30:00', '19:30:00', true, 'both on the closing edge'],
    ['19:30:01', '19:30:01', false, 'both after the window'],
    [
      '19:29:59',
      '19:30:01',
      true,
      'ticket: 19:29:59 reaching the server at 19:30:01',
    ],
    [
      '19:30:00',
      '19:31:00',
      true,
      'client on the edge, server exactly 60 s later',
    ],
    [
      '19:30:00',
      '19:31:01',
      false,
      'client 61 s off: ignored, server decides (closed)',
    ],
    [
      '19:29:00',
      '19:31:30',
      false,
      'client 150 s off: ignored, server decides (closed)',
    ],
    [
      '19:30:01',
      '19:30:30',
      false,
      'client after the window, server after it too',
    ],
    [
      '18:49:59',
      '18:50:59',
      false,
      'client trusted (60 s) and before the window; server inside does not count',
    ],
    [
      '18:49:59',
      '18:50:00',
      false,
      'client trusted (1 s) and before the window; server on the opening edge',
    ],
    [
      '19:30:01',
      '19:29:30',
      false,
      'client ahead, trusted (31 s), after closing; server inside does not count',
    ],
    ['18:49:59', '18:49:00', false, 'client before, server before'],
    [
      '18:50:00',
      '18:49:00',
      true,
      'client on the opening edge, server 60 s earlier',
    ],
    [
      '18:50:00',
      '18:48:59',
      false,
      'client 61 s ahead: ignored, server decides (before)',
    ],
    [
      '19:10:00',
      '19:00:00',
      true,
      'a client 10 min ahead is ignored; server inside',
    ],
    [
      '17:00:00',
      '19:00:00',
      true,
      'a wildly wrong client clock is ignored; server inside',
    ],
    [
      '19:00:00',
      '21:00:00',
      false,
      'a client inside but 2 h off is ignored; server closed',
    ],
  ])('client %s, server %s → %s (%s)', (client, server, counts) => {
    expect(tapInWindow(MEET, t(client), t(server))).toBe(counts);
  });

  it('with no client time the server decides alone', () => {
    expect(tapInWindow(MEET, null, t('19:30:00'))).toBe(true);
    expect(tapInWindow(MEET, null, t('19:30:01'))).toBe(false);
    expect(tapInWindow(MEET, undefined, t('18:49:59'))).toBe(false);
  });
});

describe('gpsRefusal (accuracy worse than 100 m is inaccurate, checked before the distance)', () => {
  it('names the 100 m limit once', () => {
    expect(ACCURACY_LIMIT_METRES).toBe(100);
  });

  it.each<[number | null | undefined, string | null]>([
    [99.9, null],
    [100, null],
    [100.1, 'inaccurate'],
    [1500, 'inaccurate'],
    [null, null],
    [undefined, null],
  ])('accuracy %s with the fix at the point → %s', (accuracyM, expected) => {
    expect(gpsRefusal(accuracyM, 0)).toBe(expected);
  });

  it('an inaccurate fix is never too_far, even when it is far away', () => {
    expect(gpsRefusal(2000, 5_000)).toBe('inaccurate');
    expect(gpsRefusal(2000, null)).toBe('inaccurate');
  });

  it('a good fix keeps the distance rule: far is too_far, 50 m is fine, no point is too_far', () => {
    expect(gpsRefusal(8, 50.1)).toBe('too_far');
    expect(gpsRefusal(8, 50)).toBeNull();
    expect(gpsRefusal(8, null)).toBe('too_far');
    expect(gpsRefusal(null, 5_000)).toBe('too_far');
  });
});

describe('withinReach (≤ 50 m, decided on the server)', () => {
  it.each([
    [0, true],
    [12.3, true],
    [49.9, true],
    [50, true],
    [50.1, false],
    [51, false],
    [5_000, false],
  ])('%d m → %s', (metres, ok) => {
    expect(withinReach(metres)).toBe(ok);
  });

  it('no measurement (no meeting point) is never within reach', () => {
    expect(withinReach(null)).toBe(false);
    expect(withinReach(Number.NaN)).toBe(false);
    expect(withinReach(Number.POSITIVE_INFINITY)).toBe(false);
    expect(withinReach(-1)).toBe(false);
  });

  it('agrees with the location helper on real points 49.9 m and 50.1 m north of a venue', () => {
    const venue = { lat: 52.5186, lng: 13.3761 };
    const north = (m: number) => ({
      lat: venue.lat + m / 111_195,
      lng: venue.lng,
    });
    const near = haversineMeters(venue, north(49.9));
    const far = haversineMeters(venue, north(50.1));
    expect(near).toBeLessThan(REACH_METRES);
    expect(far).toBeGreaterThan(REACH_METRES);
    expect(withinReach(near)).toBe(true);
    expect(withinReach(far)).toBe(false);
  });
});

describe('the end of the date, scans and the active check', () => {
  it('ends at meet + 2 h', () => {
    expect(dateEndsAt(MEET).toISOString()).toBe('2026-12-08T21:00:00.000Z');
  });

  it.each([
    [DateStatus.Confirmed, '20:59:59', true],
    [DateStatus.Confirmed, '21:00:00', false],
    [DateStatus.Confirmed, '18:00:00', true],
    [DateStatus.Ended, '19:10:00', false],
    [DateStatus.Cancelled, '19:10:00', false],
    [DateStatus.TimedOut, '19:10:00', false],
    [DateStatus.EndedInChat, '19:10:00', false],
  ])('%s at %s → active %s', (status, hms, active) => {
    expect(imHereActive(status, MEET, t(hms))).toBe(active);
  });

  it.each([
    ['18:49:59', false],
    ['18:50:00', true],
    ['19:30:01', true],
    ['20:59:59', true],
  ])('a scan at %s is open: %s (possible after + 30)', (hms, open) => {
    expect(scanOpen(MEET, t(hms))).toBe(open);
  });
});

describe('imHereStateOf', () => {
  const V = 'viewer';
  const P = 'partner';
  const row = (userId: string, met: boolean, hms = '18:55:00') => ({
    userId,
    met,
    createdAt: t(hms),
  });

  it('none: no row for the viewer', () => {
    expect(imHereStateOf([], V, P)).toEqual({
      state: 'none',
      met: false,
      partnerHere: false,
      partnerHereAt: null,
    });
  });

  it('none, but the partner is here (frames N and O), with the partner’s time', () => {
    expect(imHereStateOf([row(P, false, '18:52:30')], V, P)).toEqual({
      state: 'none',
      met: false,
      partnerHere: true,
      partnerHereAt: '2026-12-08T18:52:30.000Z',
    });
  });

  it('you: only the viewer is stored; the viewer’s own time is never partnerHereAt', () => {
    expect(imHereStateOf([row(V, false)], V, P)).toEqual({
      state: 'you',
      met: false,
      partnerHere: false,
      partnerHereAt: null,
    });
  });

  it('both by GPS: both stored, met stays false', () => {
    expect(
      imHereStateOf(
        [row(V, false, '18:51:00'), row(P, false, '18:58:00')],
        V,
        P,
      ),
    ).toEqual({
      state: 'both',
      met: false,
      partnerHere: true,
      partnerHereAt: '2026-12-08T18:58:00.000Z',
    });
  });

  it('both after a scan or J: met for a fact', () => {
    expect(
      imHereStateOf([row(P, true, '19:02:00'), row(V, true)], V, P),
    ).toEqual({
      state: 'both',
      met: true,
      partnerHere: true,
      partnerHereAt: '2026-12-08T19:02:00.000Z',
    });
  });

  it('ignores a row of somebody else', () => {
    expect(imHereStateOf([row('x', true)], V, P)).toEqual({
      state: 'none',
      met: false,
      partnerHere: false,
      partnerHereAt: null,
    });
  });
});

describe('iceBreakerPair (R10: one each, different, from the date id)', () => {
  const ids = Array.from(
    { length: 40 },
    (_, i) => `ib_${String(i + 1).padStart(3, '0')}`,
  );

  it('gives two different ids from the list', () => {
    const pair = iceBreakerPair('7f9c2ba4-e88f-11ea-adc1-0242ac120002', ids);
    expect(pair).not.toBeNull();
    const [a, b] = pair!;
    expect(a).not.toBe(b);
    expect(ids).toContain(a);
    expect(ids).toContain(b);
  });

  it('is deterministic for a date id and ignores the list order', () => {
    const id = '0d1c8b7e-2a3f-4b5c-9d6e-7f8091a2b3c4';
    const shuffled = [...ids].reverse();
    expect(iceBreakerPair(id, ids)).toEqual(iceBreakerPair(id, ids));
    expect(iceBreakerPair(id, shuffled)).toEqual(iceBreakerPair(id, ids));
  });

  it('differs across dates (not always the same two questions)', () => {
    const seen = new Set<string>();
    for (let i = 0; i < 50; i++) {
      const id = `00000000-0000-4000-8000-${String(i).padStart(12, '0')}`;
      seen.add(iceBreakerPair(id, ids)!.join('|'));
    }
    expect(seen.size).toBeGreaterThan(20);
  });

  it('never gives the same id twice, for 500 dates over a two-item list', () => {
    for (let i = 0; i < 500; i++) {
      const id = `00000000-0000-4000-8000-${String(i).padStart(12, '0')}`;
      const [a, b] = iceBreakerPair(id, ['ib_001', 'ib_002'])!;
      expect(a).not.toBe(b);
    }
  });

  it('is null when fewer than two questions are active (no list, no card)', () => {
    expect(iceBreakerPair('d', [])).toBeNull();
    expect(iceBreakerPair('d', ['ib_001'])).toBeNull();
  });

  it('ignores duplicates in the list', () => {
    expect(iceBreakerPair('d', ['ib_001', 'ib_001'])).toBeNull();
  });
});

describe('toImHere (the payload block, R5)', () => {
  const row = (userId: string, met: boolean, hms = '18:55:00') => ({
    userId,
    met,
    createdAt: t(hms),
  });
  const base = {
    dateId: '7f9c2ba4-e88f-11ea-adc1-0242ac120002',
    meetAt: MEET,
    viewerId: 'a',
    userAId: 'a',
    userBId: 'b',
    rows: [] as Array<{ userId: string; met: boolean; createdAt: Date }>,
    iceBreakerIds: ['ib_001', 'ib_002', 'ib_003', 'ib_004'],
    now: t('19:05:00'),
  };

  it('carries exactly the R5 keys and partnerHereAt, the window from the latest agreed time', () => {
    const block = toImHere(base);
    expect(block).toEqual({
      state: 'none',
      met: false,
      window: 'open',
      opensAt: '2026-12-08T18:50:00.000Z',
      closesAt: '2026-12-08T19:30:00.000Z',
      partnerHere: false,
      partnerHereAt: null,
      iceBreakerId: null,
    });
  });

  it('reports the window before and after', () => {
    expect(toImHere({ ...base, now: t('18:49:59') }).window).toBe('before');
    expect(toImHere({ ...base, now: t('19:30:01') }).window).toBe('closed');
  });

  it('gives each viewer the OTHER person’s time, null until the other is here', () => {
    const rows = [row('b', false, '18:52:00')];
    expect(toImHere({ ...base, rows, viewerId: 'a' })).toMatchObject({
      state: 'none',
      partnerHere: true,
      partnerHereAt: '2026-12-08T18:52:00.000Z',
    });
    expect(toImHere({ ...base, rows, viewerId: 'b' })).toMatchObject({
      state: 'you',
      partnerHere: false,
      partnerHereAt: null,
    });
  });

  it('gives no ice breaker until both are here', () => {
    const you = toImHere({ ...base, rows: [row('a', false)] });
    expect(you.state).toBe('you');
    expect(you.iceBreakerId).toBeNull();
  });

  it('once both are here, each person gets a different ice breaker', () => {
    const rows = [row('a', true), row('b', true)];
    const forA = toImHere({ ...base, rows, viewerId: 'a' });
    const forB = toImHere({ ...base, rows, viewerId: 'b' });
    expect(forA.state).toBe('both');
    expect(forB.state).toBe('both');
    expect(forA.met).toBe(true);
    expect(forA.iceBreakerId).not.toBeNull();
    expect(forB.iceBreakerId).not.toBeNull();
    expect(forA.iceBreakerId).not.toBe(forB.iceBreakerId);
    expect(iceBreakerPair(base.dateId, base.iceBreakerIds)).toEqual([
      forA.iceBreakerId,
      forB.iceBreakerId,
    ]);
  });

  it('both by GPS also get ice breakers, with met false', () => {
    const rows = [row('a', false), row('b', false)];
    const block = toImHere({ ...base, rows });
    expect(block.met).toBe(false);
    expect(block.iceBreakerId).not.toBeNull();
  });

  it('both here with an empty list: Q without a card', () => {
    const rows = [row('a', true), row('b', true)];
    expect(
      toImHere({ ...base, rows, iceBreakerIds: [] }).iceBreakerId,
    ).toBeNull();
  });

  it('never carries a method, a coordinate, a distance, a code or an id', () => {
    const rows = [
      { ...row('a', true), method: 'scan', location: { x: 1 } },
      { ...row('b', true), method: 'partner', confirmedById: 'a' },
    ];
    const json = JSON.stringify(toImHere({ ...base, rows }));
    for (const banned of [
      'method',
      'location',
      'latitude',
      'longitude',
      'accuracy',
      'distance',
      'code',
      'userId',
      'confirmedById',
      'createdAt',
      '"a"',
      '"b"',
      'scan',
      'partner"',
    ]) {
      expect(json).not.toContain(banned);
    }
    expect(Object.keys(toImHere({ ...base, rows })).sort()).toEqual([
      'closesAt',
      'iceBreakerId',
      'met',
      'opensAt',
      'partnerHere',
      'partnerHereAt',
      'state',
      'window',
    ]);
  });
});

describe('the value sets match the registry (drift guard, 1.4.44)', () => {
  const registry = JSON.parse(
    readFileSync(
      join(
        __dirname,
        '..',
        '..',
        '..',
        '..',
        'design_handoff_showup',
        'tracking',
        'enums.json',
      ),
      'utf-8',
    ),
  ) as { sets: { id: string; values?: string[] }[] };
  const setOf = (id: string) => registry.sets.find((s) => s.id === id)!.values;

  it('§41 arrival_entry is ImHereEntry, in order, with no wrapup', () => {
    expect(Object.values(ImHereEntry)).toEqual(setOf('e41'));
    expect(Object.values(ImHereEntry)).not.toContain('wrapup');
  });

  it('§52 arrival_method is ImHereMethod, in order', () => {
    expect(Object.values(ImHereMethod)).toEqual(setOf('e52'));
  });
});

describe('confirmedFacts (one arrival_confirmed per person stored, Date 03 tracking)', () => {
  const ME = 'me';
  const THEM = 'them';
  const facts = (
    stored: Array<{ userId: string; method: ImHereMethod }>,
    after: { state: 'none' | 'you' | 'both'; partnerHere: boolean },
  ) => confirmedFacts({ callerId: ME, partnerId: THEM, stored, ...after });

  it('nothing stored (a repeat, a met-only scan, a refusal) is no fact', () => {
    expect(facts([], { state: 'both', partnerHere: true })).toEqual([]);
    expect(facts([], { state: 'you', partnerHere: false })).toEqual([]);
  });

  it('the first GPS tap is_first, not both', () => {
    expect(
      facts([{ userId: ME, method: ImHereMethod.Gps }], {
        state: 'you',
        partnerHere: false,
      }),
    ).toEqual([
      {
        userId: ME,
        method: ImHereMethod.Gps,
        isFirst: true,
        bothConfirmed: false,
      },
    ]);
  });

  it('the second GPS tap makes both confirmed, not first', () => {
    expect(
      facts([{ userId: ME, method: ImHereMethod.Gps }], {
        state: 'both',
        partnerHere: true,
      }),
    ).toEqual([
      {
        userId: ME,
        method: ImHereMethod.Gps,
        isFirst: false,
        bothConfirmed: true,
      },
    ]);
  });

  it('a scan of two new people yields two: the scanner first, the code owner makes it both', () => {
    expect(
      facts(
        [
          { userId: ME, method: ImHereMethod.Scan },
          { userId: THEM, method: ImHereMethod.Scan },
        ],
        { state: 'both', partnerHere: true },
      ),
    ).toEqual([
      {
        userId: ME,
        method: ImHereMethod.Scan,
        isFirst: true,
        bothConfirmed: false,
      },
      {
        userId: THEM,
        method: ImHereMethod.Scan,
        isFirst: false,
        bothConfirmed: true,
      },
    ]);
  });

  it('a scan when the code owner was already here by GPS yields one, for the scanner, both', () => {
    expect(
      facts([{ userId: ME, method: ImHereMethod.Scan }], {
        state: 'both',
        partnerHere: true,
      }),
    ).toEqual([
      {
        userId: ME,
        method: ImHereMethod.Scan,
        isFirst: false,
        bothConfirmed: true,
      },
    ]);
  });

  it('"{name} is here" yields one, for the confirmed person, both', () => {
    expect(
      facts([{ userId: THEM, method: ImHereMethod.Partner }], {
        state: 'both',
        partnerHere: true,
      }),
    ).toEqual([
      {
        userId: THEM,
        method: ImHereMethod.Partner,
        isFirst: false,
        bothConfirmed: true,
      },
    ]);
  });

  it('per date, exactly one fact is_first and exactly one makes both confirmed', () => {
    const first = facts([{ userId: THEM, method: ImHereMethod.Gps }], {
      state: 'none',
      partnerHere: true,
    });
    const second = facts([{ userId: ME, method: ImHereMethod.Gps }], {
      state: 'both',
      partnerHere: true,
    });
    const all = [...first, ...second];
    expect(all.filter((f) => f.isFirst)).toHaveLength(1);
    expect(all.filter((f) => f.bothConfirmed)).toHaveLength(1);
  });
});

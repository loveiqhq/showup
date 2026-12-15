import { Logger } from '@nestjs/common';

import { ImHereAnnouncer, type ImHereAnnouncement } from './im-here-announcer';
import { ImHereEntry, ImHereMethod } from './util/im-here';

const A = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const B = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const MEET = new Date('2026-12-08T19:00:00Z');
const NOW = new Date('2026-12-08T18:56:30Z');
const date = { id: 'd1', userAId: A, userBId: B, scheduledAt: MEET };
const names: Record<string, string> = { [A]: 'Max', [B]: 'Leonie' };

function build(opts: { pushFails?: boolean; eventThrows?: boolean } = {}) {
  const analytics = {
    trackServerEvent: opts.eventThrows
      ? jest.fn(() => {
          throw new TypeError('sink down');
        })
      : jest.fn().mockResolvedValue(undefined),
  };
  const dispatch = {
    sendPush: opts.pushFails
      ? jest.fn().mockRejectedValue(new Error('fcm down'))
      : jest.fn().mockResolvedValue({ status: 'sent', delivered: 1 }),
  };
  const profiles = {
    findOne: jest.fn(({ where }: { where: { userId: string } }) =>
      Promise.resolve({ displayName: names[where.userId] }),
    ),
  };
  const announcer = new ImHereAnnouncer(
    analytics as never,
    dispatch as never,
    profiles as never,
  );
  return { announcer, analytics, dispatch, profiles };
}

const announcement = (
  over: Partial<ImHereAnnouncement> = {},
): ImHereAnnouncement => ({
  date,
  callerId: A,
  stored: [{ userId: A, method: ImHereMethod.Gps }],
  imHere: { state: 'you', met: false, partnerHere: false },
  entry: ImHereEntry.CoordinateCard,
  now: NOW,
  ...over,
});

describe('ImHereAnnouncer (Date 03: arrival_confirmed and date_partner_here on a stored I’m here)', () => {
  let warn: jest.SpyInstance;
  beforeEach(() => {
    warn = jest.spyOn(Logger.prototype, 'warn').mockImplementation();
  });
  afterEach(() => jest.restoreAllMocks());

  it('a GPS tap: one event for the tapper with the entry, and one push to the other person', async () => {
    const t = build();
    await t.announcer.announce(announcement());
    expect(t.analytics.trackServerEvent).toHaveBeenCalledTimes(1);
    expect(t.analytics.trackServerEvent).toHaveBeenCalledWith({
      userId: A,
      eventName: 'arrival_confirmed',
      properties: {
        date_id: 'd1',
        method: 'gps',
        entry: 'coordinate_card',
        minutes_vs_start: -3,
        is_first: true,
        both_confirmed: false,
        met: false,
      },
    });
    expect(t.dispatch.sendPush).toHaveBeenCalledTimes(1);
    expect(t.dispatch.sendPush).toHaveBeenCalledWith(
      B,
      'date_partner_here',
      { name: 'Max' },
      { type: 'date_partner_here', dateId: 'd1' },
    );
  });

  it('a scan of two new people: two events (scanner first, then the code owner), entry null, met; one push', async () => {
    const t = build();
    await t.announcer.announce(
      announcement({
        callerId: B,
        stored: [
          { userId: B, method: ImHereMethod.Scan },
          { userId: A, method: ImHereMethod.Scan },
        ],
        imHere: { state: 'both', met: true, partnerHere: true },
        entry: null,
      }),
    );
    const sent = t.analytics.trackServerEvent.mock.calls.map(
      (c) => c[0] as { userId: string; properties: Record<string, unknown> },
    );
    expect(sent.map((e) => e.userId)).toEqual([B, A]);
    expect(sent.map((e) => e.properties)).toEqual([
      {
        date_id: 'd1',
        method: 'scan',
        entry: null,
        minutes_vs_start: -3,
        is_first: true,
        both_confirmed: false,
        met: true,
      },
      {
        date_id: 'd1',
        method: 'scan',
        entry: null,
        minutes_vs_start: -3,
        is_first: false,
        both_confirmed: true,
        met: true,
      },
    ]);
    expect(t.dispatch.sendPush).toHaveBeenCalledTimes(1);
    expect(t.dispatch.sendPush.mock.calls[0][0]).toBe(A);
    expect(t.dispatch.sendPush.mock.calls[0][2]).toEqual({ name: 'Leonie' });
  });

  it('"{name} is here": one event for the confirmed person (partner, met), and the push tells that person', async () => {
    const t = build();
    await t.announcer.announce(
      announcement({
        stored: [{ userId: B, method: ImHereMethod.Partner }],
        imHere: { state: 'both', met: true, partnerHere: true },
        entry: null,
      }),
    );
    expect(t.analytics.trackServerEvent).toHaveBeenCalledTimes(1);
    expect(t.analytics.trackServerEvent.mock.calls[0][0]).toMatchObject({
      userId: B,
      properties: {
        method: 'partner',
        entry: null,
        is_first: false,
        both_confirmed: true,
        met: true,
      },
    });
    expect(t.dispatch.sendPush.mock.calls[0][0]).toBe(B);
  });

  it('nothing stored (a repeat, or a scan that only set met): no event and no push', async () => {
    const t = build();
    await t.announcer.announce(
      announcement({
        stored: [],
        imHere: { state: 'both', met: true, partnerHere: true },
      }),
    );
    expect(t.analytics.trackServerEvent).not.toHaveBeenCalled();
    expect(t.dispatch.sendPush).not.toHaveBeenCalled();
    expect(t.profiles.findOne).not.toHaveBeenCalled();
  });

  it('a push failure is swallowed and logged by the error name only', async () => {
    const t = build({ pushFails: true });
    await expect(t.announcer.announce(announcement())).resolves.toBe(undefined);
    expect(t.dispatch.sendPush).toHaveBeenCalledTimes(1);
    expect(warn).toHaveBeenCalledTimes(1);
    const line = warn.mock.calls[0][0] as string;
    expect(line).toContain('Error');
    expect(line).not.toContain('fcm down');
    expect(line).not.toContain('Max');
    expect(line).not.toContain(B);
  });

  it('an event failure does not stop the push', async () => {
    const t = build({ eventThrows: true });
    await expect(t.announcer.announce(announcement())).resolves.toBe(undefined);
    expect(t.dispatch.sendPush).toHaveBeenCalledTimes(1);
  });

  it('with no name on the profile the push sends an empty name (the catalog has neutral copy)', async () => {
    const t = build();
    t.profiles.findOne.mockResolvedValueOnce(null as never);
    await t.announcer.announce(announcement());
    expect(t.dispatch.sendPush.mock.calls[0][2]).toEqual({ name: '' });
  });

  it('never puts a coordinate, an accuracy, a distance, a code or the other person’s id in the event or the push', async () => {
    const t = build();
    await t.announcer.announce(
      announcement({
        stored: [
          { userId: A, method: ImHereMethod.Scan },
          { userId: B, method: ImHereMethod.Scan },
        ],
        imHere: { state: 'both', met: true, partnerHere: true },
        entry: null,
      }),
    );
    for (const [e] of t.analytics.trackServerEvent.mock.calls as unknown as [
      { userId: string; properties: Record<string, unknown> },
    ][]) {
      const json = JSON.stringify(e.properties);
      expect(json).not.toMatch(/lat|lon|accur|dist|metre|code/);
      expect(json).not.toContain(A);
      expect(json).not.toContain(B);
    }
    const [, , params, data] = t.dispatch.sendPush.mock.calls[0] as unknown as [
      string,
      string,
      Record<string, string>,
      Record<string, string>,
    ];
    expect(Object.keys(params)).toEqual(['name']);
    expect(data).toEqual({ type: 'date_partner_here', dateId: 'd1' });
  });
});

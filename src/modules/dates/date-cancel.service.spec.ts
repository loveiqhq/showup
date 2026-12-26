import { Logger } from '@nestjs/common';

import { DateCancelService } from './date-cancel.service';
import { DateCallOff } from './entities/date-call-off.entity';
import { DateChatMessage } from './entities/date-chat-message.entity';
import { DateChangeSuggestion } from './entities/date-change-suggestion.entity';
import { DateImHere } from './entities/date-im-here.entity';
import { DateEntity } from './entities/date.entity';
import { CancelEntry } from './util/date-cancel';
import { DateStatus } from './util/date-lifecycle';
import { ChatReason } from './util/pre-date-chat';

const A = '00000000-0000-4000-8000-000000000001';
const B = '00000000-0000-4000-8000-000000000002';
const MEET = new Date('2026-12-25T19:00:00Z');
const BEFORE = new Date('2026-12-25T18:15:00Z');
const dateRow = (over: Record<string, unknown> = {}) => ({
  id: 'd1',
  userAId: A,
  userBId: B,
  status: DateStatus.Confirmed,
  scheduledAt: MEET,
  ...over,
});

function build(
  opts: {
    date?: Record<string, unknown> | null;
    request?: Record<string, unknown> | null;
    /** exists(DateCallOff, ...) for the card rule */
    kept?: boolean;
    here?: string[];
    cantMakeItBy?: string[];
    updateAffected?: number;
  } = {},
) {
  const inserted: unknown[] = [];
  const em = {
    findOne: jest.fn((entity: unknown) => {
      if (entity === DateEntity) {
        return Promise.resolve(opts.date === undefined ? dateRow() : opts.date);
      }
      if (entity === DateCallOff) {
        return Promise.resolve(opts.request ?? null);
      }
      if (entity === DateChatMessage) {
        return Promise.resolve({ body: " I can't make it today, sorry " });
      }
      return Promise.resolve(null);
    }),
    exists: jest.fn().mockResolvedValue(opts.kept ?? false),
    find: jest.fn((entity: unknown, o: { where: { senderId?: string } }) => {
      if (entity === DateImHere) {
        return Promise.resolve((opts.here ?? []).map((userId) => ({ userId })));
      }
      if (entity === DateChatMessage) {
        return Promise.resolve(
          (opts.cantMakeItBy ?? [])
            .filter((u) => u === o.where.senderId)
            .map((senderId) => ({ senderId, reason: ChatReason.CantMakeIt })),
        );
      }
      if (entity === DateChangeSuggestion) return Promise.resolve([]);
      return Promise.resolve([]);
    }),
    update: jest.fn().mockResolvedValue({ affected: opts.updateAffected ?? 1 }),
    query: jest.fn().mockResolvedValue(undefined),
    create: jest.fn((_: unknown, v: unknown) => v),
    save: jest.fn().mockResolvedValue(undefined),
    createQueryBuilder: jest.fn(() => {
      const qb: Record<string, jest.Mock> = {};
      for (const m of ['insert', 'into', 'orIgnore']) qb[m] = jest.fn(() => qb);
      qb.values = jest.fn((v: unknown) => {
        inserted.push(v);
        return qb;
      });
      qb.execute = jest.fn().mockResolvedValue(undefined);
      return qb;
    }),
  };
  const db = { transaction: jest.fn((cb: (e: unknown) => unknown) => cb(em)) };
  const dates = {
    findOne: jest.fn().mockResolvedValue(dateRow()),
  };
  const profiles = {
    findOne: jest.fn().mockResolvedValue({ displayName: 'Max' }),
  };
  const analytics = { trackServerEvent: jest.fn() };
  const dispatch = { sendPush: jest.fn().mockResolvedValue(undefined) };
  const ends = { endsEnabled: jest.fn().mockReturnValue(true) };
  const service = new DateCancelService(
    db as never,
    dates as never,
    profiles as never,
    analytics as never,
    dispatch as never,
    ends as never,
  );
  return { service, em, analytics, dispatch, inserted };
}

const codeOf = async (p: Promise<unknown>) =>
  p.then(
    () => null,
    (e: { getResponse?: () => { code?: string } }) =>
      e.getResponse?.().code ?? 'other',
  );
const MESSAGE = 'a'.repeat(20);

describe('DateCancelService.cancel with the call-off card (Date 11)', () => {
  beforeEach(() => jest.spyOn(Logger.prototype, 'warn').mockImplementation());
  afterEach(() => jest.restoreAllMocks());

  it('calloff_card passes the gone link ONLY for the requester of a kept request, and stores the entry', async () => {
    const t = build({ kept: true, cantMakeItBy: [A] });
    const out = await t.service.cancel(
      'd1',
      A,
      // Whatever the body says, {name} reads the requester's own chat message (the fake's findOne).
      { message: 'ignored', entry: CancelEntry.CalloffCard },
      BEFORE,
    );
    expect(out).toMatchObject({
      endedByYou: true,
      reason: 'cancelled',
      cancelEntry: 'calloff_card',
    });
    expect(t.em.exists).toHaveBeenCalledWith(DateCallOff, {
      where: { dateId: 'd1', requesterId: A, answer: 'keep' },
    });
    expect(t.em.update).toHaveBeenCalledWith(
      DateEntity,
      { id: 'd1', status: DateStatus.Confirmed },
      expect.objectContaining({
        status: DateStatus.Cancelled,
        cancelledById: A,
        cancelEntry: 'calloff_card',
        cancelMessage: "I can't make it today, sorry",
      }),
    );
    // Date 07's rules apply: a permanent pair block and the event with that entry.
    expect(t.inserted).toHaveLength(1);
    expect(t.analytics.trackServerEvent.mock.calls[0][0]).toMatchObject({
      eventName: 'date_cancelled',
      properties: { entry: 'calloff_card' },
    });
  });

  it('calloff_card with no kept request of the caller is cancel_link_gone, and writes nothing', async () => {
    const t = build({ kept: false, cantMakeItBy: [A] });
    expect(
      await codeOf(
        t.service.cancel(
          'd1',
          A,
          { message: MESSAGE, entry: CancelEntry.CalloffCard },
          BEFORE,
        ),
      ),
    ).toBe('cancel_link_gone');
    expect(t.em.update).not.toHaveBeenCalled();
    expect(t.analytics.trackServerEvent).not.toHaveBeenCalled();
  });

  it('the red link stays gone for the requester after "I can’t make it today", whatever a kept request says', async () => {
    const t = build({ kept: true, cantMakeItBy: [A] });
    expect(
      await codeOf(t.service.cancel('d1', A, { message: MESSAGE }, BEFORE)),
    ).toBe('cancel_link_gone');
    expect(t.em.exists).not.toHaveBeenCalled();
  });

  it('a card cancel is still refused once the caller has an I’m here', async () => {
    const t = build({ kept: true, here: [A] });
    expect(
      await codeOf(
        t.service.cancel(
          'd1',
          A,
          { message: MESSAGE, entry: CancelEntry.CalloffCard },
          BEFORE,
        ),
      ),
    ).toBe('checked_in');
  });
});

describe('DateCancelService.cancelExpiredCallOff (Date 11)', () => {
  const open = { requesterId: A, answer: null };
  beforeEach(() => jest.spyOn(Logger.prototype, 'warn').mockImplementation());
  afterEach(() => jest.restoreAllMocks());

  it('cancels as the requester, entry calloff_expired, with their own message, under the row lock', async () => {
    const t = build({ request: open, here: [B] });
    await expect(t.service.cancelExpiredCallOff('d1', MEET)).resolves.toBe(
      true,
    );
    expect(t.em.findOne).toHaveBeenCalledWith(
      DateEntity,
      expect.objectContaining({ lock: { mode: 'pessimistic_write' } }),
    );
    expect(t.em.update).toHaveBeenCalledWith(
      DateEntity,
      { id: 'd1', status: DateStatus.Confirmed },
      expect.objectContaining({
        status: DateStatus.Cancelled,
        cancelledById: A,
        cancelEntry: 'calloff_expired',
        cancelMessage: "I can't make it today, sorry",
        enderCheckedIn: false,
        // Date 07: the match counts only if they tapped I'm here.
        partnerCheckedIn: true,
      }),
    );
    expect(t.inserted).toHaveLength(1);
    expect(t.analytics.trackServerEvent.mock.calls[0][0]).toMatchObject({
      userId: A,
      eventName: 'date_cancelled',
      properties: { entry: 'calloff_expired' },
    });
    expect(t.dispatch.sendPush).toHaveBeenCalledTimes(1);
  });

  it.each([
    [
      'the date is already over',
      { date: dateRow({ status: DateStatus.CalledOff }), request: open },
    ],
    ['no request', { request: null }],
    [
      'the request was answered',
      { request: { requesterId: A, answer: 'keep' } },
    ],
    ['the requester is here', { request: open, here: [A] }],
  ])('does nothing when %s', async (_n, opts) => {
    const t = build(opts);
    await expect(t.service.cancelExpiredCallOff('d1', MEET)).resolves.toBe(
      false,
    );
    expect(t.em.update).not.toHaveBeenCalled();
    expect(t.analytics.trackServerEvent).not.toHaveBeenCalled();
  });

  it('does nothing before the meet time, unless forced (the dev button)', async () => {
    const t = build({ request: open });
    await expect(t.service.cancelExpiredCallOff('d1', BEFORE)).resolves.toBe(
      false,
    );
    expect(t.em.update).not.toHaveBeenCalled();
    await expect(
      t.service.cancelExpiredCallOff('d1', BEFORE, { force: true }),
    ).resolves.toBe(true);
  });

  it('the loser of a race with an Agree or a cancel (a conditional update that matches nothing) is a 409, never a second outcome', async () => {
    const t = build({ request: open, updateAffected: 0 });
    expect(await codeOf(t.service.cancelExpiredCallOff('d1', MEET))).toBe(
      'date_not_active',
    );
    expect(t.analytics.trackServerEvent).not.toHaveBeenCalled();
  });
});

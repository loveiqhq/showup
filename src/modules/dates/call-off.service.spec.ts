import { Logger } from '@nestjs/common';

import { Match } from '../matching/entities/match.entity';
import { CallOffService } from './call-off.service';
import { DateCallOff } from './entities/date-call-off.entity';
import { DateChatMessage } from './entities/date-chat-message.entity';
import { DateStatusChange } from './entities/date-status-change.entity';
import { DateEntity } from './entities/date.entity';
import { DateStatus } from './util/date-lifecycle';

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
  aEndSeenAt: null,
  bEndSeenAt: null,
  ...over,
});
const requestRow = (over: Record<string, unknown> = {}) => ({
  id: 'c1',
  dateId: 'd1',
  requesterId: A,
  requestedAt: new Date('2026-12-25T18:00:00Z'),
  deadline: MEET,
  answer: null,
  answeredAt: null,
  requesterMatchAgainLockedAt: null,
  partnerMatchAgainLockedAt: null,
  ...over,
});

function build(
  opts: {
    date?: Record<string, unknown> | null;
    request?: Record<string, unknown> | null;
    sent?: boolean;
    here?: string[];
    dateUpdate?: number;
    rows?: unknown[];
  } = {},
) {
  const em = {
    findOne: jest.fn((entity: unknown) => {
      if (entity === DateEntity) {
        return Promise.resolve(opts.date === undefined ? dateRow() : opts.date);
      }
      if (entity === DateCallOff) {
        return Promise.resolve(
          opts.request === undefined ? null : opts.request,
        );
      }
      return Promise.resolve(null);
    }),
    exists: jest.fn((entity: unknown) =>
      Promise.resolve(
        entity === DateChatMessage
          ? (opts.sent ?? true)
          : entity === DateCallOff
            ? opts.request != null
            : false,
      ),
    ),
    find: jest
      .fn()
      .mockResolvedValue((opts.here ?? []).map((userId) => ({ userId }))),
    update: jest.fn((entity: unknown) =>
      Promise.resolve({
        affected: entity === DateEntity ? (opts.dateUpdate ?? 1) : 1,
      }),
    ),
    create: jest.fn((_: unknown, v: unknown) => v),
    save: jest.fn((v: unknown) =>
      Promise.resolve({ id: 'c1', ...(v as object) }),
    ),
    query: jest.fn().mockResolvedValue(undefined),
  };
  const db = {
    transaction: jest.fn((cb: (e: unknown) => unknown) => cb(em)),
    query: jest.fn().mockResolvedValue(opts.rows ?? []),
    getRepository: jest.fn(() => ({
      findOne: jest.fn().mockResolvedValue({ displayName: 'Max' }),
    })),
  };
  const analytics = { trackServerEvent: jest.fn() };
  const cancels = { cancelExpiredCallOff: jest.fn().mockResolvedValue(true) };
  const service = new CallOffService(
    db as never,
    analytics as never,
    cancels as never,
  );
  return { service, em, db, analytics, cancels };
}

const events = (a: { trackServerEvent: jest.Mock }) =>
  a.trackServerEvent.mock.calls.map(
    (c) => (c[0] as { eventName: string }).eventName,
  );
const codeOf = async (p: Promise<unknown>) =>
  p.then(
    () => null,
    (e: { getResponse?: () => { code?: string }; status?: number }) =>
      e.getResponse?.().code ?? `http ${e.status}`,
  );

describe('CallOffService.request (Date 11)', () => {
  it('stores the request under the date row lock and fires calloff_requested once', async () => {
    const t = build();
    const out = await t.service.request('d1', A, BEFORE);
    expect(out).toMatchObject({ requestedByYou: true, status: 'open' });
    expect(out.deadline).toBe(MEET.toISOString());
    expect(t.em.findOne).toHaveBeenCalledWith(
      DateEntity,
      expect.objectContaining({ lock: { mode: 'pessimistic_write' } }),
    );
    expect(t.em.save).toHaveBeenCalledTimes(1);
    expect(t.em.save.mock.calls[0][0]).toMatchObject({
      dateId: 'd1',
      requesterId: A,
      deadline: MEET,
    });
    expect(events(t.analytics)).toEqual(['calloff_requested']);
    expect(t.analytics.trackServerEvent.mock.calls[0][0]).toMatchObject({
      userId: A,
      properties: { date_id: 'd1', minutes_before_start: 45 },
    });
  });

  it.each([
    [
      'a person who did not send the message',
      { sent: false },
      'call_off_not_sender',
    ],
    ['a second request', { request: requestRow() }, 'call_off_exists'],
    [
      'a date that is over',
      { date: dateRow({ status: DateStatus.Cancelled }) },
      'date_not_active',
    ],
  ])(
    'refuses %s with 409 %s and stores and fires nothing',
    async (_n, opts, code) => {
      const t = build(opts);
      expect(await codeOf(t.service.request('d1', A, BEFORE))).toBe(code);
      expect(t.em.save).not.toHaveBeenCalled();
      expect(t.analytics.trackServerEvent).not.toHaveBeenCalled();
    },
  );

  it('refuses from the meet time on', async () => {
    const t = build();
    expect(await codeOf(t.service.request('d1', A, MEET))).toBe(
      'call_off_closed',
    );
    expect(t.em.save).not.toHaveBeenCalled();
  });

  it('404 for an unknown date and 403 for a stranger, before any rule', async () => {
    expect(
      await codeOf(build({ date: null }).service.request('d1', A, BEFORE)),
    ).toBe('http 404');
    expect(
      await codeOf(build().service.request('d1', 'stranger', BEFORE)),
    ).toBe('http 403');
  });
});

describe('CallOffService.answer (Date 11)', () => {
  const open = requestRow();

  it('Keep stores answer, entry and time, fires calloff_answered only, and changes no date state', async () => {
    const t = build({ request: open });
    const out = await t.service.answer(
      'd1',
      B,
      { answer: 'keep', entry: 'date_screen' },
      BEFORE,
    );
    expect(out.callOff).toMatchObject({
      status: 'kept',
      requestedByYou: false,
    });
    expect(out.ended).toBeUndefined();
    expect(t.em.update).toHaveBeenCalledTimes(1);
    expect(t.em.update).toHaveBeenCalledWith(
      DateCallOff,
      { id: 'c1' },
      { answer: 'keep', answerEntry: 'date_screen', answeredAt: BEFORE },
    );
    expect(events(t.analytics)).toEqual(['calloff_answered']);
    expect(t.analytics.trackServerEvent.mock.calls[0][0]).toMatchObject({
      userId: B,
      properties: {
        answer: 'keep',
        entry: 'date_screen',
        minutes_to_deadline: 45,
      },
    });
  });

  it('Agree, in one transaction: called_off, both I’m heres, suggestions closed, the match ended, history row; then the events', async () => {
    const t = build({ request: open, here: [A] });
    const out = await t.service.answer(
      'd1',
      B,
      { answer: 'agree', entry: 'chat' },
      BEFORE,
    );
    expect(t.db.transaction).toHaveBeenCalledTimes(1);
    expect(t.em.update).toHaveBeenCalledWith(
      DateEntity,
      { id: 'd1', status: DateStatus.Confirmed },
      { status: DateStatus.CalledOff, endedAt: BEFORE },
    );
    expect(t.em.update).toHaveBeenCalledWith(
      DateCallOff,
      { id: 'c1' },
      expect.objectContaining({
        answer: 'agree',
        answerEntry: 'chat',
        requesterCheckedIn: true,
        partnerCheckedIn: false,
      }),
    );
    expect(t.em.query.mock.calls[0][0]).toContain('date_change_suggestions');
    expect(t.em.update).toHaveBeenCalledWith(
      Match,
      expect.objectContaining({ status: 'active' }),
      expect.objectContaining({ status: 'cancelled' }),
    );
    expect(t.em.save.mock.calls[0][0]).toMatchObject({
      fromStatus: DateStatus.Confirmed,
      toStatus: DateStatus.CalledOff,
    });
    expect(t.em.create).toHaveBeenCalledWith(
      DateStatusChange,
      expect.anything(),
    );
    // The answerer (B) reads the outcome: not here, called off, no pronoun-bearing text.
    expect(out.ended).toMatchObject({
      reason: 'called_off',
      name: 'Max',
      youWereHere: false,
      endedByYou: false,
    });
    expect(events(t.analytics)).toEqual([
      'calloff_answered',
      'date_called_off',
    ]);
    expect(t.analytics.trackServerEvent.mock.calls[1][0]).toMatchObject({
      properties: {
        requester_checked_in: true,
        partner_checked_in: false,
        minutes_before_start: 45,
      },
    });
  });

  it.each([
    ['the requester', A, { request: open }, 'call_off_requester'],
    ['no request', B, { request: null }, 'call_off_not_found'],
    [
      'an answered request',
      B,
      { request: requestRow({ answer: 'keep' }) },
      'call_off_answered',
    ],
    [
      'a date another write closed',
      B,
      { request: open, date: dateRow({ status: DateStatus.Cancelled }) },
      'date_not_active',
    ],
  ])(
    'refuses %s with 409 %s and writes and fires nothing',
    async (_n, who, opts, code) => {
      const t = build(opts);
      expect(
        await codeOf(
          t.service.answer(
            'd1',
            who,
            { answer: 'agree', entry: 'chat' },
            BEFORE,
          ),
        ),
      ).toBe(code);
      expect(t.em.update).not.toHaveBeenCalled();
      expect(t.analytics.trackServerEvent).not.toHaveBeenCalled();
      expect(t.cancels.cancelExpiredCallOff).not.toHaveBeenCalled();
    },
  );

  it('refuses an answer from the meet time on with call_off_expired', async () => {
    const t = build({ request: open });
    expect(
      await codeOf(
        t.service.answer('d1', B, { answer: 'agree', entry: 'chat' }, MEET),
      ),
    ).toBe('call_off_expired');
    expect(t.em.update).not.toHaveBeenCalled();
    // The sweep runs for this date at once, so the refetch after the 409 finds the requester's cancel.
    expect(t.cancels.cancelExpiredCallOff).toHaveBeenCalledWith('d1', MEET);
  });

  it('the loser of a race: a conditional update that matches no row is 409 date_not_active, nothing fired', async () => {
    const t = build({ request: open, dateUpdate: 0 });
    expect(
      await codeOf(
        t.service.answer('d1', B, { answer: 'agree', entry: 'chat' }, BEFORE),
      ),
    ).toBe('date_not_active');
    expect(t.analytics.trackServerEvent).not.toHaveBeenCalled();
    // The request row was not written either: the throw rolls the transaction back.
    expect(t.em.update).not.toHaveBeenCalledWith(
      DateCallOff,
      expect.anything(),
      expect.anything(),
    );
  });
});

describe('CallOffService.matchAgain (Date 11)', () => {
  const off = dateRow({ status: DateStatus.CalledOff });

  it('stores the caller’s own answer on every tap, in their own column only', async () => {
    const t = build({ date: off, request: requestRow({ answer: 'agree' }) });
    await t.service.matchAgain('d1', A, { answer: 'yes' });
    await t.service.matchAgain('d1', A, { answer: 'no' });
    await t.service.matchAgain('d1', B, { answer: 'yes' });
    expect(t.em.update.mock.calls.map((c) => (c as unknown[])[2])).toEqual([
      { requesterMatchAgain: 'yes' },
      { requesterMatchAgain: 'no' },
      { partnerMatchAgain: 'yes' },
    ]);
    expect(t.analytics.trackServerEvent).not.toHaveBeenCalled();
  });

  it('refuses any date that was not called off, and after the person has seen the outcome', async () => {
    const live = build({ request: requestRow() });
    expect(
      await codeOf(live.service.matchAgain('d1', A, { answer: 'yes' })),
    ).toBe('date_not_called_off');
    const seen = build({
      date: dateRow({ status: DateStatus.CalledOff, aEndSeenAt: new Date() }),
      request: requestRow({ answer: 'agree' }),
    });
    expect(
      await codeOf(seen.service.matchAgain('d1', A, { answer: 'yes' })),
    ).toBe('match_again_closed');
    // The other person has not left yet.
    await expect(
      seen.service.matchAgain('d1', B, { answer: 'no' }),
    ).resolves.toBeUndefined();
    const locked = build({
      date: off,
      request: requestRow({
        answer: 'agree',
        partnerMatchAgainLockedAt: new Date(),
      }),
    });
    expect(
      await codeOf(locked.service.matchAgain('d1', B, { answer: 'yes' })),
    ).toBe('match_again_closed');
  });
});

describe('CallOffService.lockMatchAgain and expireDue (Date 11)', () => {
  beforeEach(() => jest.spyOn(Logger.prototype, 'log').mockImplementation());
  beforeEach(() => jest.spyOn(Logger.prototype, 'warn').mockImplementation());
  afterEach(() => jest.restoreAllMocks());

  it('fires match_again_answered once per locked answer, with it, and nothing when there is none', async () => {
    const some = build({
      rows: [[{ requester: true, answer: 'yes' }], 1] as never,
    });
    // `db.query` of an UPDATE ... RETURNING is [rows, count] under pg.
    some.db.query.mockResolvedValue([[{ requester: true, answer: 'yes' }], 1]);
    await some.service.lockMatchAgain('d1', A, BEFORE);
    expect(events(some.analytics)).toEqual(['match_again_answered']);
    expect(some.analytics.trackServerEvent.mock.calls[0][0]).toMatchObject({
      userId: A,
      properties: { date_id: 'd1', answer: 'yes' },
    });

    const none = build();
    none.db.query.mockResolvedValue([[], 0]);
    await none.service.lockMatchAgain('d1', A, BEFORE);
    expect(none.analytics.trackServerEvent).not.toHaveBeenCalled();
    // The SQL only passes an answered, still unlocked row: a second run adds nothing.
    const sql = none.db.query.mock.calls[0][0] as string;
    expect(sql).toContain('_locked_at" IS NULL');
    expect(sql).toContain('_match_again" IS NOT NULL');
  });

  it('expireDue cancels each due request through the date cancel, counts them, and survives one failure', async () => {
    const t = build({ rows: [{ id: 'd1' }, { id: 'd2' }, { id: 'd3' }] });
    t.cancels.cancelExpiredCallOff
      .mockResolvedValueOnce(true)
      .mockRejectedValueOnce(new TypeError('db down'))
      .mockResolvedValueOnce(false);
    await expect(t.service.expireDue(MEET)).resolves.toBe(1);
    expect(t.cancels.cancelExpiredCallOff.mock.calls.map((c) => c[0])).toEqual([
      'd1',
      'd2',
      'd3',
    ]);
    const sql = t.db.query.mock.calls[0][0] as string;
    expect(sql).toContain(`d."status" = 'confirmed'`);
    expect(sql).toContain('c."answer" IS NULL');
    expect(sql).toContain('"date_im_here"');
  });
});

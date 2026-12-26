import {
  ConflictException,
  ForbiddenException,
  Logger,
  NotFoundException,
} from '@nestjs/common';

import { DateEndService } from './date-end.service';
import { DateImHere } from './entities/date-im-here.entity';
import { DateEntity } from './entities/date.entity';
import { Match } from '../matching/entities/match.entity';
import { DatePairBlock } from './entities/date-pair-block.entity';
import { dateRecordFor } from './util/show-up-record';
import { EndEntry, EndReason } from './util/date-end';
import { DateStatus } from './util/date-lifecycle';

const ME = '00000000-0000-4000-8000-000000000001';
const THEM = '00000000-0000-4000-8000-000000000002';
const NOW = new Date('2026-11-21T19:30:00Z');
const dateRow = (over: Record<string, unknown> = {}) => ({
  id: 'd1',
  userAId: ME,
  userBId: THEM,
  status: DateStatus.Confirmed,
  scheduledAt: new Date('2026-11-21T19:00:00Z'),
  ...over,
});

function build(
  opts: {
    row?: Record<string, unknown>;
    committed?: string[];
    /** Marks every stored I'm here row as met for a fact. */
    met?: boolean;
    affected?: number;
    flag?: string;
    nodeEnv?: string;
    pushFails?: boolean;
  } = {},
) {
  const row = opts.row ?? dateRow();
  const inserts: Array<{ entity?: unknown; values?: Record<string, unknown> }> =
    [];
  const em = {
    findOne: jest.fn().mockResolvedValue(row),
    find: jest.fn().mockResolvedValue(
      (opts.committed ?? []).map((userId) => ({
        userId,
        met: opts.met ?? false,
      })),
    ),
    update: jest.fn().mockResolvedValue({ affected: opts.affected ?? 1 }),
    createQueryBuilder: jest.fn(() => {
      const call: { entity?: unknown; values?: Record<string, unknown> } = {};
      const qb = {
        insert: () => qb,
        into: (entity: unknown) => ((call.entity = entity), qb),
        values: (v: Record<string, unknown>) => ((call.values = v), qb),
        orIgnore: () => qb,
        execute: () => (inserts.push(call), Promise.resolve({})),
      };
      return qb;
    }),
    create: jest.fn((_: unknown, v: unknown) => v),
    save: jest.fn().mockResolvedValue(undefined),
  };
  const analytics = { trackServerEvent: jest.fn() };
  const flags = {
    create: jest.fn((v: unknown) => v),
    save: jest.fn().mockResolvedValue(undefined),
  };
  const config = {
    get: jest.fn((key: string) =>
      key === 'DATE_ENDS_ENABLED' ? opts.flag : (opts.nodeEnv ?? 'test'),
    ),
  };
  const dispatch = {
    sendPush: opts.pushFails
      ? jest.fn().mockRejectedValue(new Error('push down'))
      : jest.fn().mockResolvedValue({ status: 'sent', delivered: 1 }),
  };
  const names: Record<string, string> = { [ME]: 'Max', [THEM]: 'Leonie' };
  const service = new DateEndService(
    {
      transaction: (cb: (e: unknown) => unknown) => cb(em),
      manager: {
        exists: jest.fn(
          (_: unknown, { where }: { where: { userId: string } }) =>
            Promise.resolve((opts.committed ?? []).includes(where.userId)),
        ),
      },
    } as never,
    { findOne: jest.fn().mockResolvedValue(row) } as never,
    flags as never,
    {
      findOne: jest.fn(({ where }: { where: { userId: string } }) =>
        Promise.resolve({ displayName: names[where.userId] }),
      ),
    } as never,
    analytics as never,
    config as never,
    dispatch as never,
  );
  return { service, em, analytics, flags, dispatch, inserts };
}

const body = (reason: EndReason, entry = EndEntry.EndDateBar) => ({
  reason,
  entry,
});
const code = async (p: Promise<unknown>) => {
  try {
    await p;
  } catch (e) {
    return (e as ConflictException).getResponse() as {
      code?: string;
      statusCode?: number;
    };
  }
  throw new Error('did not throw');
};

describe('DateEndService.end', () => {
  it('stores the reason, entry, ender, time and both I’m here states, and closes the match', async () => {
    const { service, em } = build({ committed: [ME] });
    const out = await service.end(
      'd1',
      ME,
      body(EndReason.Uncomfortable, EndEntry.Report),
      NOW,
    );
    expect(out).toEqual({
      dateId: 'd1',
      name: 'Leonie',
      endedByYou: true,
      reason: 'uncomfortable',
    });
    expect(em.update).toHaveBeenCalledWith(
      DateEntity,
      { id: 'd1', status: DateStatus.Confirmed },
      {
        status: DateStatus.Ended,
        endedById: ME,
        endedAt: NOW,
        endReason: EndReason.Uncomfortable,
        endEntry: EndEntry.Report,
        enderCheckedIn: true,
        partnerCheckedIn: false,
        endMetConfirmed: false,
        endConfirmedPartner: true,
      },
    );
    expect(em.update).toHaveBeenCalledWith(
      Match,
      expect.objectContaining({ status: 'active' }),
      { status: 'cancelled' },
    );
    // "Checked in" is a stored I'm here of that person (Date 03), read under the date's lock.
    expect(em.find).toHaveBeenCalledWith(DateImHere, {
      where: { dateId: 'd1' },
      select: { userId: true, met: true },
    });
  });

  it('fires date_ended once, with met_confirmed, the I’m here booleans and checked_in_count', async () => {
    const { service, analytics } = build({ committed: [ME, THEM] });
    await service.end('d1', ME, body(EndReason.PartnerNoShow), NOW);
    expect(analytics.trackServerEvent).toHaveBeenCalledTimes(1);
    expect(analytics.trackServerEvent).toHaveBeenCalledWith({
      userId: ME,
      eventName: 'date_ended',
      properties: {
        date_id: 'd1',
        end_reason: 'partner_no_show',
        entry: 'end_date_bar',
        checked_in_count: 2,
        ender_checked_in: true,
        partner_checked_in: true,
        met_confirmed: false,
        minutes_vs_start: 30,
      },
    });
  });

  it('sends date_partner_ended to the match only, once, after the end commits', async () => {
    const { service, dispatch, em } = build({ committed: [ME] });
    await service.end('d1', ME, body(EndReason.Uncomfortable), NOW);
    expect(dispatch.sendPush).toHaveBeenCalledTimes(1);
    expect(dispatch.sendPush).toHaveBeenCalledWith(
      THEM,
      'date_partner_ended',
      { name: 'Max' },
      { type: 'date_partner_ended', dateId: 'd1' },
    );
    expect(dispatch.sendPush).not.toHaveBeenCalledWith(
      ME,
      expect.anything(),
      expect.anything(),
      expect.anything(),
    );
    expect(em.update.mock.invocationCallOrder[0]).toBeLessThan(
      dispatch.sendPush.mock.invocationCallOrder[0],
    );
  });

  it('a failed push never fails the end', async () => {
    const warn = jest.spyOn(Logger.prototype, 'warn').mockImplementation();
    const { service } = build({ pushFails: true, committed: [ME] });
    await expect(
      service.end('d1', ME, body(EndReason.Met), NOW),
    ).resolves.toMatchObject({ reason: 'met' });
    expect(warn).toHaveBeenCalledWith(expect.not.stringContaining('Leonie'));
    warn.mockRestore();
  });

  it('a refused end pushes nothing', async () => {
    const ended = build({ row: dateRow({ status: DateStatus.Ended }) });
    await code(ended.service.end('d1', ME, body(EndReason.Met), NOW));
    const raced = build({ affected: 0, committed: [ME] });
    await code(raced.service.end('d1', ME, body(EndReason.Met), NOW));
    const early = build({ committed: [ME] });
    await code(
      early.service.end(
        'd1',
        ME,
        body(EndReason.PartnerNoShow),
        new Date('2026-11-21T18:00:00Z'),
      ),
    );
    const unchecked = build();
    await code(
      unchecked.service.end('d1', ME, body(EndReason.Uncomfortable), NOW),
    );
    for (const b of [ended, raced, early, unchecked]) {
      expect(b.dispatch.sendPush).not.toHaveBeenCalled();
    }
  });

  it('refuses a date that is not confirmed with 409 date_not_active, firing nothing', async () => {
    const { service, analytics, em } = build({
      row: dateRow({ status: DateStatus.Ended }),
    });
    const res = await code(service.end('d1', ME, body(EndReason.Met), NOW));
    expect(res).toMatchObject({ statusCode: 409, code: 'date_not_active' });
    expect(em.update).not.toHaveBeenCalled();
    expect(analytics.trackServerEvent).not.toHaveBeenCalled();
  });

  it('answers a lost race (the conditional update changed nothing) as date_not_active', async () => {
    const { service, analytics } = build({ affected: 0, committed: [ME] });
    const res = await code(service.end('d1', ME, body(EndReason.Met), NOW));
    expect(res.code).toBe('date_not_active');
    expect(analytics.trackServerEvent).not.toHaveBeenCalled();
  });

  it.each([
    // [label, reason, now, committed, met, code]
    [
      'met before the meet time',
      EndReason.Met,
      '18:59:59',
      [ME],
      false,
      'before_meet',
    ],
    [
      'a no-show before meet + 10',
      EndReason.PartnerNoShow,
      '19:09:59',
      [ME],
      false,
      'before_no_show_time',
    ],
    [
      'a no-show after met for a fact',
      EndReason.PartnerNoShow,
      '19:30:00',
      [ME, THEM],
      true,
      'met_for_a_fact',
    ],
    [
      'a no-show with no I’m here',
      EndReason.PartnerNoShow,
      '19:30:00',
      [],
      false,
      'not_checked_in',
    ],
    [
      'an uncomfortable end with only their I’m here',
      EndReason.Uncomfortable,
      '19:30:00',
      [THEM],
      false,
      'not_checked_in',
    ],
    [
      'met with no I’m here',
      EndReason.Met,
      '19:30:00',
      [],
      false,
      'not_checked_in',
    ],
  ] as const)(
    'refuses %s with 409 %s, storing, firing and pushing nothing',
    async (_label, reason, time, committed, met, expected) => {
      const b = build({ committed: [...committed], met });
      const res = await code(
        b.service.end('d1', ME, body(reason), new Date(`2026-11-21T${time}Z`)),
      );
      expect(res).toMatchObject({ statusCode: 409, code: expected });
      expect(b.em.update).not.toHaveBeenCalled();
      expect(b.inserts).toEqual([]);
      expect(b.analytics.trackServerEvent).not.toHaveBeenCalled();
      expect(b.dispatch.sendPush).not.toHaveBeenCalled();
    },
  );

  it('answers each refusal with its own text', async () => {
    const text = async (reason: EndReason, time: string, met = false) =>
      (
        (await (async () => {
          try {
            await build({ committed: [ME], met }).service.end(
              'd1',
              ME,
              body(reason),
              new Date(`2026-11-21T${time}Z`),
            );
          } catch (e) {
            return (e as ConflictException).getResponse();
          }
        })()) as { message: string }
      ).message;
    expect(await text(EndReason.Met, '18:00:00')).toBe(
      'The date can be ended from the agreed meet time',
    );
    expect(await text(EndReason.PartnerNoShow, '19:05:00')).toBe(
      'A no-show can be reported only from 10 minutes after the agreed meet time',
    );
    expect(await text(EndReason.PartnerNoShow, '19:30:00', true)).toBe(
      "You two met for a fact, so a no-show can't be reported",
    );
  });

  describe('R6: Yes and Head out now confirm the other person', () => {
    it.each([EndReason.Met, EndReason.Uncomfortable])(
      'inserts their I’m here as partner after %s, and the stored booleans keep the moment before',
      async (reason) => {
        const b = build({ committed: [ME] });
        await b.service.end('d1', ME, body(reason), NOW);
        const here = b.inserts.find((i) => i.entity === DateImHere);
        expect(here?.values).toEqual({
          dateId: 'd1',
          userId: THEM,
          method: 'partner',
          met: false,
          confirmedById: ME,
        });
        expect(b.em.update).toHaveBeenCalledWith(
          DateEntity,
          expect.anything(),
          expect.objectContaining({
            partnerCheckedIn: false,
            endConfirmedPartner: true,
          }),
        );
      },
    );

    it('inserts nothing for a no-show, and nothing when they are already confirmed', async () => {
      const noShow = build({ committed: [ME] });
      await noShow.service.end('d1', ME, body(EndReason.PartnerNoShow), NOW);
      expect(noShow.inserts.filter((i) => i.entity === DateImHere)).toEqual([]);
      expect(noShow.em.update).toHaveBeenCalledWith(
        DateEntity,
        expect.anything(),
        expect.objectContaining({ endConfirmedPartner: false }),
      );
      const both = build({ committed: [ME, THEM] });
      await both.service.end('d1', ME, body(EndReason.Met), NOW);
      expect(both.inserts.filter((i) => i.entity === DateImHere)).toEqual([]);
    });

    it('their show-up record reads confirmed after a Yes when they never tapped', async () => {
      const b = build({ committed: [ME] });
      await b.service.end('d1', ME, body(EndReason.Met), NOW);
      const stored = b.inserts
        .filter((i) => i.entity === DateImHere)
        .map((i) => i.values?.userId as string);
      const record = (userId: string, here: string[]) =>
        dateRecordFor(
          {
            status: DateStatus.Ended,
            userAId: ME,
            userBId: THEM,
            scheduledAt: new Date('2026-11-21T19:00:00Z'),
            cancelledById: null,
            aConfirmedHappened: false,
            bConfirmedHappened: false,
            hereUserIds: here,
          },
          userId,
        );
      expect(record(THEM, [ME])).toEqual({ counts: true, confirmed: false });
      expect(record(THEM, [ME, ...stored])).toEqual({
        counts: true,
        confirmed: true,
      });
    });
  });

  describe('R8: the pair block', () => {
    it('is written once on uncomfortable, for the ordered pair, and on nothing else', async () => {
      const b = build({ committed: [ME] });
      await b.service.end('d1', ME, body(EndReason.Uncomfortable), NOW);
      const [low, high] = [ME, THEM].sort();
      expect(b.inserts.filter((i) => i.entity === DatePairBlock)).toEqual([
        {
          entity: DatePairBlock,
          values: {
            userLow: low,
            userHigh: high,
            dateId: 'd1',
            reason: 'uncomfortable',
          },
        },
      ]);
      for (const reason of [EndReason.Met, EndReason.PartnerNoShow]) {
        const other = build({ committed: [ME] });
        await other.service.end('d1', ME, body(reason), NOW);
        expect(other.inserts.filter((i) => i.entity === DatePairBlock)).toEqual(
          [],
        );
      }
    });
  });

  it('met_confirmed follows the stored met flag on date_ended and the date row', async () => {
    const b = build({ committed: [ME, THEM], met: true });
    await b.service.end('d1', ME, body(EndReason.Met), NOW);
    expect(b.analytics.trackServerEvent).toHaveBeenCalledWith(
      expect.objectContaining({
        properties: expect.objectContaining({ met_confirmed: true }),
      }),
    );
    expect(b.em.update).toHaveBeenCalledWith(
      DateEntity,
      expect.anything(),
      expect.objectContaining({ endMetConfirmed: true }),
    );
  });

  it('two concurrent ends end it once: one 200, one 409 date_not_active, one date_ended', async () => {
    // A stateful date row and a transaction queue stand in for the row lock.
    const row = dateRow() as Record<string, unknown>;
    const b = build({ row, committed: [ME, THEM] });
    b.em.update.mockImplementation(
      (entity: unknown, where: { status?: string }, set: object) => {
        if (entity !== DateEntity) return Promise.resolve({ affected: 1 });
        if (row.status !== where.status)
          return Promise.resolve({ affected: 0 });
        Object.assign(row, set);
        return Promise.resolve({ affected: 1 });
      },
    );
    let queue: Promise<unknown> = Promise.resolve();
    (b.service as unknown as { db: unknown }).db = {
      transaction: (cb: (e: unknown) => Promise<unknown>) => {
        const run = queue.then(() => cb(b.em));
        queue = run.catch(() => undefined);
        return run;
      },
    };
    const results = await Promise.allSettled([
      b.service.end('d1', ME, body(EndReason.Met), NOW),
      b.service.end('d1', THEM, body(EndReason.Met), NOW),
    ]);
    expect(results.map((r) => r.status).sort()).toEqual([
      'fulfilled',
      'rejected',
    ]);
    const lost = results.find(
      (r) => r.status === 'rejected',
    ) as PromiseRejectedResult;
    expect((lost.reason as ConflictException).getResponse()).toMatchObject({
      code: 'date_not_active',
    });
    expect(b.analytics.trackServerEvent).toHaveBeenCalledTimes(1);
    expect(b.dispatch.sendPush).toHaveBeenCalledTimes(1);
  });

  it('lets We met end once you are here', async () => {
    const { service, analytics } = build({ committed: [ME] });
    await expect(
      service.end('d1', ME, body(EndReason.Met), NOW),
    ).resolves.toMatchObject({ reason: 'met' });
    expect(analytics.trackServerEvent).toHaveBeenCalledTimes(1);
  });

  it('is a 404 with the switch off, a 403 for a stranger', async () => {
    await expect(
      build({ flag: 'false' }).service.end('d1', ME, body(EndReason.Met), NOW),
    ).rejects.toBeInstanceOf(NotFoundException);
    await expect(
      build().service.end(
        'd1',
        '00000000-0000-4000-8000-000000000009',
        body(EndReason.Met),
        NOW,
      ),
    ).rejects.toBeInstanceOf(ForbiddenException);
  });
});

describe('DateEndService.flagDiscomfort', () => {
  it('stores one row per call and fires problem_stay_flagged each time', async () => {
    const { service, flags, analytics } = build({ committed: [ME] });
    await service.flagDiscomfort('d1', ME, NOW);
    await service.flagDiscomfort('d1', ME, NOW);
    expect(flags.save).toHaveBeenCalledTimes(2);
    expect(flags.save).toHaveBeenCalledWith({ dateId: 'd1', userId: ME });
    expect(analytics.trackServerEvent).toHaveBeenCalledTimes(2);
    expect(analytics.trackServerEvent).toHaveBeenCalledWith({
      userId: ME,
      eventName: 'problem_stay_flagged',
      properties: { date_id: 'd1', minutes_vs_start: 30 },
    });
  });

  it('is a 404 with the switch off and a 409 once the date is over', async () => {
    await expect(
      build({ flag: 'false' }).service.flagDiscomfort('d1', ME, NOW),
    ).rejects.toBeInstanceOf(NotFoundException);
    const over = build({ row: dateRow({ status: DateStatus.Cancelled }) });
    expect((await code(over.service.flagDiscomfort('d1', ME, NOW))).code).toBe(
      'date_not_active',
    );
    expect(over.flags.save).not.toHaveBeenCalled();
  });

  it('is a 409 not_checked_in without your own I’m here, and stores nothing', async () => {
    const theirsOnly = build({ committed: [THEM] });
    expect(
      (await code(theirsOnly.service.flagDiscomfort('d1', ME, NOW))).code,
    ).toBe('not_checked_in');
    expect(theirsOnly.flags.save).not.toHaveBeenCalled();
    expect(theirsOnly.analytics.trackServerEvent).not.toHaveBeenCalled();
  });
});

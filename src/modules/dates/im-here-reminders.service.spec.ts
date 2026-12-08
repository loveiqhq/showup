import { Logger } from '@nestjs/common';

import {
  CLAIM_DUE_REMINDERS,
  ImHereRemindersService,
  REMINDER_SWEEP_LIMIT,
} from './im-here-reminders.service';

const A = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const B = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const NOW = new Date('2026-12-08T19:00:00Z');
const names: Record<string, string> = { [A]: 'Max', [B]: 'Leonie' };

function build(
  opts: {
    open?: Array<{ date_id: string; user_id: string }>;
    nudge?: Array<{ date_id: string; user_id: string }>;
    pushFailsFor?: string;
  } = {},
) {
  const query = jest
    .fn()
    .mockResolvedValueOnce([opts.open ?? [], (opts.open ?? []).length])
    .mockResolvedValueOnce(opts.nudge ?? []);
  const dates = {
    findOne: jest.fn(({ where }: { where: { id: string } }) =>
      Promise.resolve({ id: where.id, userAId: A, userBId: B }),
    ),
  };
  const profiles = {
    findOne: jest.fn(({ where }: { where: { userId: string } }) =>
      Promise.resolve({ displayName: names[where.userId] }),
    ),
  };
  const dispatch = {
    sendPush: jest.fn((userId: string) =>
      userId === opts.pushFailsFor
        ? Promise.reject(new Error('fcm down'))
        : Promise.resolve({ status: 'sent', delivered: 1 }),
    ),
  };
  const service = new ImHereRemindersService(
    { query } as never,
    dates as never,
    profiles as never,
    dispatch as never,
  );
  return { service, query, dispatch };
}

describe('ImHereRemindersService.sendDue (R11: meet − 10 and meet + 5, once, only without an I’m here)', () => {
  let warn: jest.SpyInstance;
  beforeEach(() => {
    jest.spyOn(Logger.prototype, 'log').mockImplementation();
    warn = jest.spyOn(Logger.prototype, 'warn').mockImplementation();
  });
  afterEach(() => jest.restoreAllMocks());

  it('claims each kind with its own meet range, the clock and the limit', async () => {
    const t = build();
    await expect(t.service.sendDue(NOW)).resolves.toBe(0);
    expect(t.query).toHaveBeenCalledTimes(2);
    expect(t.query.mock.calls[0]).toEqual([
      CLAIM_DUE_REMINDERS,
      [
        'open_push',
        new Date('2026-12-08T18:55:00Z'),
        new Date('2026-12-08T19:10:00Z'),
        NOW,
        REMINDER_SWEEP_LIMIT,
      ],
    ]);
    expect(t.query.mock.calls[1]).toEqual([
      CLAIM_DUE_REMINDERS,
      [
        'nudge_push',
        new Date('2026-12-08T18:30:00Z'),
        new Date('2026-12-08T18:55:00Z'),
        NOW,
        REMINDER_SWEEP_LIMIT,
      ],
    ]);
    expect(t.dispatch.sendPush).not.toHaveBeenCalled();
  });

  it('the claim is the once-guard: only a confirmed date, no stored I’m here, no reminder of the kind yet', () => {
    const sql = CLAIM_DUE_REMINDERS.replace(/\s+/g, ' ');
    expect(sql).toContain('INSERT INTO "date_im_here_reminders"');
    // Typed, or Postgres reads a parameter in a SELECT list as text and refuses the INSERT.
    expect(sql).toContain('$1::"im_here_reminder_kind", $4::timestamptz');
    expect(sql).toContain(`d."status" = 'confirmed'`);
    expect(sql).toContain('d."scheduled_at" > $2 AND d."scheduled_at" <= $3');
    expect(sql).toMatch(/NOT EXISTS \( SELECT 1 FROM "date_im_here" h/);
    expect(sql).toMatch(
      /NOT EXISTS \( SELECT 1 FROM "date_im_here_reminders" r/,
    );
    expect(sql).toContain(
      'ON CONFLICT ("date_id", "user_id", "kind") DO NOTHING',
    );
    expect(sql).toContain('RETURNING "date_id", "user_id"');
  });

  it('pushes each claimed person once, with the other person’s first name and the date id only', async () => {
    const t = build({
      open: [{ date_id: 'd1', user_id: A }],
      nudge: [
        { date_id: 'd2', user_id: B },
        { date_id: 'd3', user_id: A },
      ],
    });
    await expect(t.service.sendDue(NOW)).resolves.toBe(3);
    expect(t.dispatch.sendPush.mock.calls).toEqual([
      [
        A,
        'date_im_here_open',
        { name: 'Leonie' },
        { type: 'date_im_here_open', dateId: 'd1' },
      ],
      [
        B,
        'date_im_here_nudge',
        { name: 'Max' },
        { type: 'date_im_here_nudge', dateId: 'd2' },
      ],
      [
        A,
        'date_im_here_nudge',
        { name: 'Leonie' },
        { type: 'date_im_here_nudge', dateId: 'd3' },
      ],
    ]);
  });

  it('one failed push does not stop the rest, and is logged by the error name only', async () => {
    const t = build({
      open: [
        { date_id: 'd1', user_id: A },
        { date_id: 'd1', user_id: B },
      ],
      pushFailsFor: A,
    });
    await expect(t.service.sendDue(NOW)).resolves.toBe(2);
    expect(t.dispatch.sendPush).toHaveBeenCalledTimes(2);
    expect(warn).toHaveBeenCalledTimes(1);
    const line = warn.mock.calls[0][0] as string;
    expect(line).toContain('d1');
    expect(line).toContain('Error');
    expect(line).not.toContain('fcm down');
    expect(line).not.toContain(A);
  });
});

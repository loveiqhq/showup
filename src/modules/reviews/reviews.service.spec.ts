import {
  BadRequestException,
  ConflictException,
  NotFoundException,
} from '@nestjs/common';

import { DateEntity } from '../dates/entities/date.entity';
import { EndReason } from '../dates/util/date-end';
import { DateStatus } from '../dates/util/date-lifecycle';
import { DateReview } from './entities/date-review.entity';
import { ReviewsService } from './reviews.service';

const ME = '00000000-0000-4000-8000-000000000001';
const THEM = '00000000-0000-4000-8000-000000000002';
const row = (over: Record<string, unknown> = {}) => ({
  id: 'd1',
  userAId: ME,
  userBId: THEM,
  status: DateStatus.Ended,
  endReason: EndReason.Met,
  endedById: ME,
  ...over,
});
const FULL = {
  selfAttendance: 'on_time',
  partnerAttendance: 'on_time',
  metAtPlace: false,
  metPlaceText: ' Cafe Mitte ',
  metAtTime: false,
  metTime: '19:30',
  vibe: 'see_again',
  charmIds: ['spark', 'kind', 'spark'],
};

function build(
  opts: { date?: unknown; existing?: boolean; inserted?: boolean } = {},
) {
  const date = 'date' in opts ? opts.date : row();
  const em = {
    findOne: jest.fn().mockResolvedValue(date),
    exists: jest.fn().mockResolvedValue(opts.existing ?? false),
    query: jest
      .fn()
      .mockImplementation((sql: string) =>
        Promise.resolve(
          /INTO date_reviews\s/.test(sql)
            ? opts.inserted === false
              ? []
              : [{ id: 'r1' }]
            : [],
        ),
      ),
  };
  const analytics = { trackServerEvent: jest.fn() };
  const service = new ReviewsService(
    { transaction: (cb: (e: unknown) => unknown) => cb(em) } as never,
    analytics as never,
  );
  return { service, em, analytics };
}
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
const sqls = (em: { query: jest.Mock }) =>
  em.query.mock.calls.map((c: unknown[]) => String(c[0]));

describe('ReviewsService.submit', () => {
  it('locks the date row, stores the review, the free text apart, the giver charms and the counts', async () => {
    const { service, em } = build();
    await expect(service.submit('d1', ME, FULL)).resolves.toEqual({
      reviewSent: true,
    });
    expect(em.findOne).toHaveBeenCalledWith(DateEntity, {
      where: { id: 'd1' },
      lock: { mode: 'pessimistic_write' },
    });
    const calls = sqls(em);
    expect(calls).toHaveLength(4);
    expect(calls[0]).toMatch(
      /INSERT INTO date_reviews[\s\S]*ON CONFLICT[\s\S]*DO NOTHING[\s\S]*RETURNING/,
    );
    expect(calls[1]).toMatch(/date_review_free_text/);
    expect(calls[2]).toMatch(/date_review_charms/);
    expect(calls[3]).toMatch(/charm_counts[\s\S]*ON CONFLICT[\s\S]*count \+ 1/);
    // The review row: no typed text in it.
    expect(em.query.mock.calls[0][1]).toEqual([
      'd1',
      ME,
      'normal',
      'met',
      'on_time',
      'on_time',
      false,
      false,
      'see_again',
      ['spark', 'kind'],
    ]);
    expect(em.query.mock.calls[1][1]).toEqual(['r1', 'Cafe Mitte', '19:30']);
    expect(em.query.mock.calls[2][1]).toEqual(['r1', ['spark', 'kind']]);
    // Counted on the RECEIVER, once per distinct charm.
    expect(em.query.mock.calls[3][1]).toEqual([THEM, ['spark', 'kind']]);
  });

  it('the receiver is the other person whichever side the sender is', async () => {
    const { service, em } = build({
      date: row({ userAId: THEM, userBId: ME }),
    });
    await service.submit('d1', ME, FULL);
    expect(em.query.mock.calls[3][1][0]).toBe(THEM);
  });

  it('writes no free-text row and no charm rows when there is none', async () => {
    const { service, em } = build();
    await service.submit('d1', ME, {
      selfAttendance: 'on_time',
      partnerAttendance: 'on_time',
      metAtPlace: true,
      metAtTime: true,
      vibe: 'not_my_vibe',
    });
    expect(sqls(em)).toHaveLength(1);
  });

  it('fires rating_submitted once, after the commit, without the typed text or the match id', async () => {
    const { service, analytics } = build();
    await service.submit('d1', ME, FULL);
    expect(analytics.trackServerEvent).toHaveBeenCalledTimes(1);
    const call = analytics.trackServerEvent.mock.calls[0][0];
    expect(call.userId).toBe(ME);
    expect(call.eventName).toBe('rating_submitted');
    const text = JSON.stringify(call.properties);
    expect(text).not.toContain('Cafe Mitte');
    expect(text).not.toContain('19:30');
    expect(text).not.toContain(THEM);
    expect(call.properties).toMatchObject({
      date_id: 'd1',
      variant: 'normal',
      end_reason: 'met',
      would_meet_again: true,
      charm_count: 2,
    });
  });

  it('a second send answers success and stores and fires nothing', async () => {
    const { service, em, analytics } = build({ existing: true });
    await expect(service.submit('d1', ME, FULL)).resolves.toEqual({
      reviewSent: true,
    });
    expect(em.query).not.toHaveBeenCalled();
    expect(analytics.trackServerEvent).not.toHaveBeenCalled();
  });

  it('a unique violation that slips past the lock is still a success with nothing stored or fired', async () => {
    const { service, em, analytics } = build({ inserted: false });
    await expect(service.submit('d1', ME, FULL)).resolves.toEqual({
      reviewSent: true,
    });
    expect(em.query).toHaveBeenCalledTimes(1);
    expect(analytics.trackServerEvent).not.toHaveBeenCalled();
  });

  it('404 for a date that does not exist', async () => {
    const { service } = build({ date: null });
    await expect(service.submit('d1', ME, FULL)).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });

  it('409 not_on_date for someone who is not on the date', async () => {
    const { service, em } = build();
    expect(await code(service.submit('d1', 'stranger', FULL))).toMatchObject({
      statusCode: 409,
      code: 'not_on_date',
    });
    expect(em.query).not.toHaveBeenCalled();
  });

  it('409 date_not_ended while the date is still confirmed', async () => {
    const { service } = build({
      date: row({ status: DateStatus.Confirmed, endReason: null }),
    });
    expect(await code(service.submit('d1', ME, FULL))).toMatchObject({
      code: 'date_not_ended',
    });
  });

  it('409 review_not_required where the variant carries no review (a chat end; the match of a cancel)', async () => {
    const chat = build({
      date: row({ status: DateStatus.EndedInChat, endReason: null }),
    });
    expect(await code(chat.service.submit('d1', ME, FULL))).toMatchObject({
      code: 'review_not_required',
    });
    const cancelled = build({
      date: row({
        status: DateStatus.Cancelled,
        endReason: null,
        cancelledById: THEM,
        penaltyPoints: 10,
      }),
    });
    expect(await code(cancelled.service.submit('d1', ME, FULL))).toMatchObject({
      code: 'review_not_required',
    });
  });

  it('409 review_variant_unsupported for a variant this ticket does not build', async () => {
    const claimed = build({
      date: row({ endReason: EndReason.PartnerNoShow, endedById: THEM }),
    });
    expect(await code(claimed.service.submit('d1', ME, FULL))).toMatchObject({
      code: 'review_variant_unsupported',
    });
  });

  it('the ender of a no-show answers the normal review', async () => {
    const { service } = build({
      date: row({ endReason: EndReason.PartnerNoShow }),
    });
    await expect(
      service.submit('d1', ME, {
        selfAttendance: 'on_time',
        partnerAttendance: 'no',
      }),
    ).resolves.toEqual({ reviewSent: true });
  });

  it('a timed-out date gives both people the normal review', async () => {
    const { service } = build({
      date: row({
        status: DateStatus.TimedOut,
        endReason: EndReason.TimedOut,
        endedById: null,
      }),
    });
    await expect(service.submit('d1', THEM, FULL)).resolves.toEqual({
      reviewSent: true,
    });
  });

  it('400 with the rule that was broken, and nothing stored', async () => {
    const { service, em, analytics } = build();
    await expect(
      service.submit('d1', ME, { ...FULL, metPlaceText: '  ' }),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(em.query).not.toHaveBeenCalled();
    expect(analytics.trackServerEvent).not.toHaveBeenCalled();
  });

  it('looks for an existing review of this person for this date only', async () => {
    const { service, em } = build({ existing: true });
    await service.submit('d1', ME, FULL);
    expect(em.exists).toHaveBeenCalledWith(DateReview, {
      where: { dateId: 'd1', userId: ME },
    });
  });
});

describe('ReviewsService.sentFor', () => {
  it('reads whether the person has a review for the date', async () => {
    const exists = jest.fn().mockResolvedValue(true);
    const service = new ReviewsService(
      { getRepository: () => ({ exists }) } as never,
      {} as never,
    );
    await expect(service.sentFor('d1', ME)).resolves.toBe(true);
    expect(exists).toHaveBeenCalledWith({
      where: { dateId: 'd1', userId: ME },
    });
  });
});

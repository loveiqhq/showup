import { EndReason } from '../../dates/util/date-end';
import { DateStatus } from '../../dates/util/date-lifecycle';
import {
  REVIEW_VARIANTS,
  reviewVariantOf,
  type ReviewVariantRow,
} from './review-variant';

const A = '00000000-0000-4000-8000-00000000000a';
const B = '00000000-0000-4000-8000-00000000000b';
const row = (over: Partial<ReviewVariantRow>): ReviewVariantRow => ({
  userAId: A,
  userBId: B,
  status: DateStatus.Ended,
  endReason: null,
  endedById: null,
  cancelledById: null,
  penaltyPoints: null,
  ...over,
});

describe('REVIEW_VARIANTS', () => {
  it('is exactly registry section 47, in order', () => {
    expect(REVIEW_VARIANTS).toEqual([
      'normal',
      'claimed_no_show',
      'claimed_discomfort',
      'you_no_show',
      'uncomfortable',
      'unsafe',
    ]);
  });
});

describe('reviewVariantOf', () => {
  it('met gives normal to both people', () => {
    const r = row({ endReason: EndReason.Met, endedById: A });
    expect(reviewVariantOf(r, A)).toBe('normal');
    expect(reviewVariantOf(r, B)).toBe('normal');
  });

  it('timed_out gives normal to both people, with nobody having ended it', () => {
    const r = row({
      status: DateStatus.TimedOut,
      endReason: EndReason.TimedOut,
    });
    expect(reviewVariantOf(r, A)).toBe('normal');
    expect(reviewVariantOf(r, B)).toBe('normal');
  });

  it('partner_no_show: the ender gets normal, the other person claimed_no_show', () => {
    const r = row({ endReason: EndReason.PartnerNoShow, endedById: A });
    expect(reviewVariantOf(r, A)).toBe('normal');
    expect(reviewVariantOf(r, B)).toBe('claimed_no_show');
  });

  it('uncomfortable: the ender gets uncomfortable, the other person claimed_discomfort', () => {
    const r = row({ endReason: EndReason.Uncomfortable, endedById: B });
    expect(reviewVariantOf(r, B)).toBe('uncomfortable');
    expect(reviewVariantOf(r, A)).toBe('claimed_discomfort');
  });

  it('a Date 07 cancel: the canceller gets you_no_show, the other person no review', () => {
    const r = row({
      status: DateStatus.Cancelled,
      cancelledById: A,
      penaltyPoints: 15,
    });
    expect(reviewVariantOf(r, A)).toBe('you_no_show');
    expect(reviewVariantOf(r, B)).toBeNull();
  });

  it('an older cancel (no penalty stored) carries no review', () => {
    const r = row({ status: DateStatus.Cancelled, cancelledById: A });
    expect(reviewVariantOf(r, A)).toBeNull();
  });

  it('an end in the chat carries no review for either person', () => {
    const r = row({ status: DateStatus.EndedInChat, endedById: A });
    expect(reviewVariantOf(r, A)).toBeNull();
    expect(reviewVariantOf(r, B)).toBeNull();
  });

  it('a date still confirmed, or an ended one with no reason, carries none', () => {
    expect(
      reviewVariantOf(row({ status: DateStatus.Confirmed }), A),
    ).toBeNull();
    expect(reviewVariantOf(row({ endReason: null }), A)).toBeNull();
  });

  it('a stranger gets none', () => {
    const r = row({ endReason: EndReason.Met, endedById: A });
    expect(reviewVariantOf(r, 'someone-else')).toBeNull();
  });
});

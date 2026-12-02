import { EndReason } from '../../dates/util/date-end';
import { DateStatus } from '../../dates/util/date-lifecycle';
import {
  BLOCKING_VARIANTS,
  isReviewBlocked,
  reviewBlockEnabled,
  type ReviewBlockRow,
} from './review-lock';

const A = 'user-a';
const B = 'user-b';
const row = (over: Partial<ReviewBlockRow> = {}): ReviewBlockRow => ({
  userAId: A,
  userBId: B,
  status: DateStatus.Ended,
  endReason: EndReason.Met,
  endedById: A,
  ownReviewSent: false,
  ...over,
});

describe('isReviewBlocked', () => {
  it('blocks an unsent normal review, for either side of a met date', () => {
    expect(isReviewBlocked([row()], A)).toBe(true);
    expect(isReviewBlocked([row()], B)).toBe(true);
  });

  it('blocks a timed-out date, and the ender of a partner no-show', () => {
    expect(
      isReviewBlocked(
        [row({ status: DateStatus.TimedOut, endReason: EndReason.TimedOut })],
        B,
      ),
    ).toBe(true);
    expect(
      isReviewBlocked([row({ endReason: EndReason.PartnerNoShow })], A),
    ).toBe(true);
  });

  it('is released by the person own review only', () => {
    expect(isReviewBlocked([row({ ownReviewSent: true })], A)).toBe(false);
    expect(isReviewBlocked([row({ ownReviewSent: false })], A)).toBe(true);
  });

  it('has no timeout: the rule takes no clock, so an old date blocks like a new one', () => {
    expect(isReviewBlocked.length).toBe(2);
    expect(isReviewBlocked([row()], A)).toBe(true);
  });

  it('does not block variants whose review cannot be sent yet', () => {
    expect(
      isReviewBlocked([row({ endReason: EndReason.PartnerNoShow })], B),
    ).toBe(false);
    expect(
      isReviewBlocked([row({ endReason: EndReason.Uncomfortable })], A),
    ).toBe(false);
    expect(
      isReviewBlocked([row({ endReason: EndReason.Uncomfortable })], B),
    ).toBe(false);
    expect(
      isReviewBlocked(
        [
          row({
            status: DateStatus.Cancelled,
            endReason: null,
            cancelledById: A,
            penaltyPoints: 3,
          }),
        ],
        A,
      ),
    ).toBe(false);
  });

  it('does not block a chat end, a cancel by the other side, a live date or no date', () => {
    expect(isReviewBlocked([row({ status: DateStatus.EndedInChat })], A)).toBe(
      false,
    );
    expect(
      isReviewBlocked(
        [
          row({
            status: DateStatus.Cancelled,
            endReason: null,
            cancelledById: B,
            penaltyPoints: 3,
          }),
        ],
        A,
      ),
    ).toBe(false);
    expect(isReviewBlocked([row({ status: DateStatus.Confirmed })], A)).toBe(
      false,
    );
    expect(isReviewBlocked([], A)).toBe(false);
  });

  it('is not about a stranger', () => {
    expect(isReviewBlocked([row()], 'someone-else')).toBe(false);
  });

  it('blocks when any one of several dates is unsent', () => {
    expect(isReviewBlocked([row({ ownReviewSent: true }), row()], A)).toBe(
      true,
    );
  });

  it('is scoped to normal only, in one place', () => {
    expect(BLOCKING_VARIANTS).toEqual(['normal']);
  });
});

describe('reviewBlockEnabled', () => {
  it.each([
    ['true', true],
    [' TRUE ', true],
    ['false', false],
    ['1', false],
    ['yes', false],
    ['', false],
    [undefined, false],
  ])('%p -> %p', (flag, on) => {
    expect(reviewBlockEnabled(flag)).toBe(on);
  });
});

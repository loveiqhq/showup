import {
  accountGoneCase,
  EndCase,
  reviewPendingFor,
  timedOutCase,
} from './date-close';

describe('timedOutCase (Date 09, SHOWUP-218)', () => {
  it.each([
    [true, true, true, EndCase.Met],
    [false, true, true, EndCase.Both],
    [false, true, false, EndCase.You],
    [false, false, true, EndCase.Other],
    [false, false, false, EndCase.None],
  ])('met %s, you %s, partner %s is %s', (met, youHere, partnerHere, want) => {
    expect(timedOutCase({ met, youHere, partnerHere })).toBe(want);
  });
});

describe('accountGoneCase (Date 12, SHOWUP-219)', () => {
  const meetAt = new Date('2026-12-28T19:00:00Z');
  const at = (ms: number) => new Date(meetAt.getTime() + ms);

  it('is A until the meet time, even with an early I’m here, then B or C by it', () => {
    expect(accountGoneCase({ meetAt, now: at(-1), youHere: false })).toBe(
      EndCase.GoneBeforeMeet,
    );
    expect(accountGoneCase({ meetAt, now: at(0), youHere: true })).toBe(
      EndCase.GoneHere,
    );
    expect(accountGoneCase({ meetAt, now: at(0), youHere: false })).toBe(
      EndCase.GoneNotHere,
    );
  });
});

it('only Date 09 A to C owe a review', () => {
  expect(Object.values(EndCase).filter(reviewPendingFor)).toEqual([
    EndCase.Met,
    EndCase.Both,
    EndCase.You,
  ]);
});

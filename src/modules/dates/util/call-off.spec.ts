import {
  callOffAnswerRefusal,
  callOffRequestRefusal,
  callOffViewOf,
  canCallOffNow,
  mutualYes,
} from './call-off';

const MEET = new Date('2026-12-25T19:00:00Z');
const BEFORE = new Date('2026-12-25T18:15:00Z');
const REQ = 'requester';
const OTHER = 'other';
const open = {
  requesterId: REQ,
  requestedAt: new Date('2026-12-25T18:00:00Z'),
  deadline: MEET,
  answer: null,
  answeredAt: null,
};

describe('callOffRequestRefusal (Date 11)', () => {
  const ok = {
    confirmed: true,
    isSender: true,
    exists: false,
    meetAt: MEET,
    now: BEFORE,
  };

  it('allows the sender of "I can\'t make it today", once, before the meet time', () => {
    expect(callOffRequestRefusal(ok)).toBeNull();
  });

  it('refuses a person who did not send it, a second request, and the meet time on', () => {
    expect(callOffRequestRefusal({ ...ok, isSender: false })).toBe(
      'call_off_not_sender',
    );
    expect(callOffRequestRefusal({ ...ok, exists: true })).toBe(
      'call_off_exists',
    );
    expect(callOffRequestRefusal({ ...ok, now: MEET })).toBe('call_off_closed');
    expect(
      callOffRequestRefusal({ ...ok, now: new Date(MEET.getTime() + 1) }),
    ).toBe('call_off_closed');
    // One second before is still open.
    expect(
      callOffRequestRefusal({ ...ok, now: new Date(MEET.getTime() - 1000) }),
    ).toBeNull();
  });

  it('a date that is not confirmed is date_not_active before anything else', () => {
    expect(
      callOffRequestRefusal({
        ...ok,
        confirmed: false,
        isSender: false,
        exists: true,
        now: MEET,
      }),
    ).toBe('date_not_active');
  });
});

describe('callOffAnswerRefusal (Date 11)', () => {
  const ok = {
    confirmed: true,
    request: { requesterId: REQ, answer: null },
    answererId: OTHER,
    meetAt: MEET,
    now: BEFORE,
  };

  it('allows only the other person, on an open request, before the meet time', () => {
    expect(callOffAnswerRefusal(ok)).toBeNull();
    expect(callOffAnswerRefusal({ ...ok, answererId: REQ })).toBe(
      'call_off_requester',
    );
    expect(callOffAnswerRefusal({ ...ok, request: null })).toBe(
      'call_off_not_found',
    );
    expect(
      callOffAnswerRefusal({
        ...ok,
        request: { requesterId: REQ, answer: 'keep' },
      }),
    ).toBe('call_off_answered');
    expect(callOffAnswerRefusal({ ...ok, now: MEET })).toBe('call_off_expired');
  });

  it('the loser of a race finds the date no longer active', () => {
    expect(callOffAnswerRefusal({ ...ok, confirmed: false })).toBe(
      'date_not_active',
    );
  });
});

describe('callOffViewOf and canCallOffNow (Date 11)', () => {
  it('an open request reads open to both people, with who asked', () => {
    expect(callOffViewOf(open, REQ, MEET, BEFORE)).toEqual({
      requestedByYou: true,
      status: 'open',
      sentAt: '2026-12-25T18:00:00.000Z',
      deadline: MEET.toISOString(),
    });
    expect(callOffViewOf(open, OTHER, MEET, BEFORE)?.requestedByYou).toBe(
      false,
    );
  });

  it('a kept request carries answeredAt; the deadline is the latest agreed meet time', () => {
    const later = new Date(MEET.getTime() + 30 * 60_000);
    const view = callOffViewOf(
      { ...open, answer: 'keep', answeredAt: BEFORE },
      REQ,
      later,
      BEFORE,
    );
    expect(view).toMatchObject({
      status: 'kept',
      answeredAt: BEFORE.toISOString(),
      deadline: later.toISOString(),
    });
  });

  it('nothing is read for no request, an agreed one (an outcome) or an expired open one (a cancel)', () => {
    expect(callOffViewOf(null, REQ, MEET, BEFORE)).toBeNull();
    expect(
      callOffViewOf(
        { ...open, answer: 'agree', answeredAt: BEFORE },
        REQ,
        MEET,
        BEFORE,
      ),
    ).toBeNull();
    expect(callOffViewOf(open, REQ, MEET, MEET)).toBeNull();
  });

  it('canCallOff needs the message, no request ever, and time left; a decline never brings it back', () => {
    const ok = {
      cantMakeIt: true,
      requestExists: false,
      meetAt: MEET,
      now: BEFORE,
    };
    expect(canCallOffNow(ok)).toBe(true);
    expect(canCallOffNow({ ...ok, cantMakeIt: false })).toBe(false);
    expect(canCallOffNow({ ...ok, requestExists: true })).toBe(false);
    expect(canCallOffNow({ ...ok, now: MEET })).toBe(false);
  });
});

describe('mutualYes (Date 11, would_meet_again)', () => {
  it('only Yes + Yes lifts the block', () => {
    expect(mutualYes('yes', 'yes')).toBe(true);
    for (const [a, b] of [
      ['yes', 'no'],
      ['no', 'yes'],
      ['no', 'no'],
      ['yes', null],
      [null, 'yes'],
      [null, null],
    ] as const) {
      expect(mutualYes(a, b)).toBe(false);
    }
  });
});

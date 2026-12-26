import {
  DateStatus,
  NEVER_HAPPENED,
  canTransition,
  transitionError,
} from './date-lifecycle';

describe('date lifecycle state machine', () => {
  it('exposes the five stages', () => {
    expect(DateStatus.Confirmed).toBe('confirmed');
    expect(DateStatus.Cancelled).toBe('cancelled');
    expect(DateStatus.Completed).toBe('completed');
    expect(DateStatus.NoShowReported).toBe('no_show_reported');
    expect(DateStatus.Disputed).toBe('disputed');
    expect(DateStatus.EndedInChat).toBe('ended_in_chat');
  });

  it('lets a confirmed date end in the chat, and nothing follows it (Date 02)', () => {
    expect(canTransition(DateStatus.Confirmed, DateStatus.EndedInChat)).toBe(
      true,
    );
    for (const to of Object.values(DateStatus)) {
      expect(canTransition(DateStatus.EndedInChat, to)).toBe(false);
    }
  });

  it('lets a confirmed date time out (Date 09), and nothing follows it', () => {
    expect(DateStatus.TimedOut).toBe('timed_out');
    expect(canTransition(DateStatus.Confirmed, DateStatus.TimedOut)).toBe(true);
    for (const to of Object.values(DateStatus)) {
      expect(canTransition(DateStatus.TimedOut, to)).toBe(false);
    }
  });

  it('allows the moves out of "confirmed"', () => {
    expect(canTransition(DateStatus.Confirmed, DateStatus.Cancelled)).toBe(
      true,
    );
    expect(canTransition(DateStatus.Confirmed, DateStatus.Completed)).toBe(
      true,
    );
    expect(canTransition(DateStatus.Confirmed, DateStatus.NoShowReported)).toBe(
      true,
    );
  });

  it('blocks nonsensical jumps', () => {
    // Confirmed cannot jump straight to disputed
    expect(canTransition(DateStatus.Confirmed, DateStatus.Disputed)).toBe(
      false,
    );
    // Cancelled and completed are terminal
    expect(canTransition(DateStatus.Cancelled, DateStatus.Completed)).toBe(
      false,
    );
    expect(canTransition(DateStatus.Completed, DateStatus.Cancelled)).toBe(
      false,
    );
  });

  it('allows a reported no-show to be disputed or resolved as completed', () => {
    expect(canTransition(DateStatus.NoShowReported, DateStatus.Disputed)).toBe(
      true,
    );
    expect(canTransition(DateStatus.NoShowReported, DateStatus.Completed)).toBe(
      true,
    );
  });

  it('transitionError is null for an allowed move and a message for a blocked one', () => {
    expect(
      transitionError(DateStatus.Confirmed, DateStatus.Completed),
    ).toBeNull();
    expect(
      transitionError(DateStatus.Cancelled, DateStatus.Completed),
    ).not.toBeNull();
  });
});

describe('called off together (Date 11)', () => {
  it('lets a confirmed date be called off, and nothing follows it', () => {
    expect(DateStatus.CalledOff).toBe('called_off');
    expect(canTransition(DateStatus.Confirmed, DateStatus.CalledOff)).toBe(
      true,
    );
    for (const to of Object.values(DateStatus)) {
      expect(canTransition(DateStatus.CalledOff, to)).toBe(false);
    }
  });

  it('is a date that never happened: it books nobody a date', () => {
    expect(NEVER_HAPPENED).toContain(DateStatus.CalledOff);
  });
});

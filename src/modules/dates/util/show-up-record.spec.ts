import { EndReason } from './date-end';
import { DateStatus } from './date-lifecycle';
import {
  dateRecordFor,
  RecordDateRow,
  SHOW_UP_RECORD_SIZE,
  showUpRecordOf,
} from './show-up-record';

const P = 'p';
const OTHER = 'o';

const row = (over: Partial<RecordDateRow> = {}): RecordDateRow => ({
  status: DateStatus.Ended,
  userAId: P,
  userBId: OTHER,
  scheduledAt: new Date('2026-12-01T18:00:00Z'),
  cancelledById: null,
  aConfirmedHappened: false,
  bConfirmedHappened: false,
  hereUserIds: [],
  ...over,
});

describe('dateRecordFor (R10, proof rules §2)', () => {
  it('a stored I’m here stands across every finished status', () => {
    for (const status of [
      DateStatus.Cancelled,
      DateStatus.EndedInChat,
      DateStatus.Ended,
      DateStatus.TimedOut,
    ]) {
      expect(dateRecordFor(row({ status, hereUserIds: [P] }), P)).toEqual({
        counts: true,
        confirmed: true,
      });
    }
  });

  it('account gone (Date 12): own I’m here counts, none is no date, the gone account’s facts are unused', () => {
    const gone = row({ endReason: EndReason.AccountGone, endedById: OTHER });
    expect(dateRecordFor(gone, P)).toEqual({ counts: false, confirmed: false });
    const here = { ...gone, hereUserIds: [P, OTHER] };
    expect(dateRecordFor(here, P)).toEqual({ counts: true, confirmed: true });
    expect(dateRecordFor(here, OTHER).counts).toBe(false);
  });

  it('account gone before the meet time counts for nobody, even with an early I’m here (Date 12 A)', () => {
    const base = row({
      endReason: EndReason.AccountGone,
      endedById: OTHER,
      hereUserIds: [P],
    });
    const at = (ms: number) => new Date(base.scheduledAt.getTime() + ms);
    expect(dateRecordFor({ ...base, endedAt: at(-1) }, P).counts).toBe(false);
    expect(dateRecordFor({ ...base, endedAt: at(0) }, P)).toEqual({
      counts: true,
      confirmed: true,
    });
  });

  it('the canceller counts as not confirmed; the other person does not count', () => {
    const cancelled = row({ status: DateStatus.Cancelled, cancelledById: P });
    expect(dateRecordFor(cancelled, P)).toEqual({
      counts: true,
      confirmed: false,
    });
    expect(dateRecordFor(cancelled, OTHER).counts).toBe(false);
  });

  it('a date called off in the chat counts for neither', () => {
    const off = row({ status: DateStatus.EndedInChat });
    expect(dateRecordFor(off, P).counts).toBe(false);
    expect(dateRecordFor(off, OTHER).counts).toBe(false);
  });

  it('ended and timed out without an I’m here count as not confirmed', () => {
    for (const status of [DateStatus.Ended, DateStatus.TimedOut]) {
      expect(dateRecordFor(row({ status }), P)).toEqual({
        counts: true,
        confirmed: false,
      });
    }
  });

  it('legacy completed, no_show_reported and disputed are confirmed by the person’s own flag', () => {
    for (const status of [
      DateStatus.Completed,
      DateStatus.NoShowReported,
      DateStatus.Disputed,
    ]) {
      expect(
        dateRecordFor(row({ status, aConfirmedHappened: true }), P),
      ).toEqual({ counts: true, confirmed: true });
      expect(
        dateRecordFor(row({ status, bConfirmedHappened: true }), P),
      ).toEqual({ counts: true, confirmed: false });
      expect(
        dateRecordFor(row({ status, bConfirmedHappened: true }), OTHER),
      ).toEqual({ counts: true, confirmed: true });
    }
  });

  it('an unrecognised or future status counts for nobody: no fact, no record (proof rules §1)', () => {
    const unknown = 'rescheduled_by_ops' as unknown as DateStatus;
    expect(
      dateRecordFor(row({ status: unknown, aConfirmedHappened: true }), P),
    ).toEqual({ counts: false, confirmed: false });
    expect(
      dateRecordFor(row({ status: unknown, bConfirmedHappened: true }), OTHER),
    ).toEqual({ counts: false, confirmed: false });
  });

  it('a still-confirmed date is not finished, so it never counts', () => {
    expect(dateRecordFor(row({ status: DateStatus.Confirmed }), P).counts).toBe(
      false,
    );
  });
});

describe('showUpRecordOf', () => {
  const day = (n: number) => new Date(Date.UTC(2026, 10, n, 18));
  const ok = (n: number) => row({ scheduledAt: day(n), hereUserIds: [P] });
  const missed = (n: number) => row({ scheduledAt: day(n) });
  const skipped = (n: number) =>
    row({ scheduledAt: day(n), status: DateStatus.EndedInChat });

  it('is 0 of 0 with no dates', () => {
    expect(showUpRecordOf([], P)).toEqual({ confirmed: 0, counted: 0 });
  });

  it('holds the size at 5', () => {
    expect(SHOW_UP_RECORD_SIZE).toBe(5);
  });

  it('counts two confirmed dates as 2 of 2', () => {
    expect(showUpRecordOf([ok(1), ok(2)], P)).toEqual({
      confirmed: 2,
      counted: 2,
    });
  });

  it('takes the newest 5 counted dates: 9 dates give 4 of 5', () => {
    // newest first: ✓ ✗ ✓ ✓ ✓ | ✗ ✗ ✗ ✗
    const rows = [
      ok(9),
      missed(8),
      ok(7),
      ok(6),
      ok(5),
      missed(4),
      missed(3),
      missed(2),
      missed(1),
    ];
    expect(showUpRecordOf(rows, P)).toEqual({ confirmed: 4, counted: 5 });
  });

  it('skips dates that do not count instead of letting them use up a place', () => {
    const rows = [ok(6), skipped(5), ok(4), skipped(3), missed(2), ok(1)];
    expect(showUpRecordOf(rows, P)).toEqual({ confirmed: 3, counted: 4 });
  });

  it('orders by meet time, newest first, whatever order the rows come in', () => {
    const rows = [missed(1), ok(2), ok(3), ok(4), ok(5), ok(6)];
    expect(showUpRecordOf(rows, P)).toEqual({ confirmed: 5, counted: 5 });
    expect(showUpRecordOf([...rows].reverse(), P)).toEqual({
      confirmed: 5,
      counted: 5,
    });
  });
});

describe('a date called off together (Date 11, proof rules §7)', () => {
  const off = row({ status: DateStatus.CalledOff });

  it('counts for neither person', () => {
    expect(dateRecordFor(off, P)).toEqual({ counts: false, confirmed: false });
    expect(dateRecordFor(off, OTHER)).toEqual({
      counts: false,
      confirmed: false,
    });
  });

  it('an I’m here stored before the Agree stays a confirmed counted date, for that person only', () => {
    const here = row({ status: DateStatus.CalledOff, hereUserIds: [P] });
    expect(dateRecordFor(here, P)).toEqual({ counts: true, confirmed: true });
    expect(dateRecordFor(here, OTHER)).toEqual({
      counts: false,
      confirmed: false,
    });
  });

  it('sits out of the last 5: a called-off date takes no slot, an earned one does', () => {
    const rows = [
      row({
        status: DateStatus.CalledOff,
        scheduledAt: new Date('2026-12-10T18:00:00Z'),
      }),
      row({
        status: DateStatus.CalledOff,
        scheduledAt: new Date('2026-12-09T18:00:00Z'),
        hereUserIds: [P],
      }),
      row({
        status: DateStatus.Ended,
        scheduledAt: new Date('2026-12-08T18:00:00Z'),
      }),
    ];
    expect(showUpRecordOf(rows, P)).toEqual({ confirmed: 1, counted: 2 });
    expect(showUpRecordOf(rows, OTHER)).toEqual({ confirmed: 0, counted: 1 });
  });
});

import { isTimeZone, meetDay, meetTime, roundedDistanceKm } from './search';

const at = (iso: string) => new Date(iso);
const span = (start: string, end: string) => ({
  start: at(start),
  end: at(end),
});

describe('roundedDistanceKm', () => {
  it('is 0 ("< 1 km") under a kilometre, decided on the metres not the rounding', () => {
    expect(roundedDistanceKm(0)).toBe(0);
    expect(roundedDistanceKm(900)).toBe(0);
    expect(roundedDistanceKm(999.9)).toBe(0);
  });

  it('is whole kilometres from one km up', () => {
    expect(roundedDistanceKm(1000)).toBe(1);
    expect(roundedDistanceKm(1200)).toBe(1);
    expect(roundedDistanceKm(1500)).toBe(2);
    expect(roundedDistanceKm(14_499)).toBe(14);
  });

  it('never turns a bad number into a distance', () => {
    expect(roundedDistanceKm(Number.NaN)).toBe(0);
  });
});

describe('meetTime (SHOWUP-222)', () => {
  const rules = {
    meet_buffer_min: 60,
    date_length_min: 30,
    meet_round_min: 15,
  };
  const today = (from: string, to: string) =>
    span(`2026-12-28T${from}:00Z`, `2026-12-28T${to}:00Z`);
  const evening = [today('18:00', '22:00')];
  const lateHour = [today('18:00', '19:00')];
  const tomorrow = span('2026-12-29T12:00:00Z', '2026-12-29T15:00:00Z');

  // The ticket's worked examples, by number. `now` and the hours are read in UTC.
  it.each([
    [1, evening, '14:00', '2026-12-28T18:00:00Z'],
    [2, evening, '19:00', '2026-12-28T20:00:00Z'],
    [3, evening, '19:10', '2026-12-28T20:15:00Z'],
    [4, evening, '20:30', '2026-12-28T21:30:00Z'],
    [5, evening, '20:31', null],
    [6, lateHour, '18:20', null],
    [7, [...lateHour, tomorrow], '18:20', '2026-12-29T12:00:00Z'],
    [8, evening, '20:00', '2026-12-28T21:00:00Z'],
    [9, evening, '20:20', '2026-12-28T21:30:00Z'],
    [10, evening, '20:45', null],
    [12, evening, '19:10', '2026-12-28T20:15:00Z'],
  ])('worked example %i', (_n, hours, now, expected) => {
    expect(meetTime(hours, hours, at(`2026-12-28T${now}:00Z`), rules)).toEqual(
      expected && at(expected),
    );
  });

  it('worked example 11: still fits at 20:30, and not a moment later', () => {
    const fits = (now: string) =>
      meetTime(evening, evening, at(`2026-12-28T${now}Z`), rules) != null;
    expect(fits('20:30:00.000')).toBe(true);
    expect(fits('20:30:00.001')).toBe(false);
  });

  it('is bound by the hours BOTH hold, in time order whatever order they come in', () => {
    const a = [tomorrow, today('17:00', '21:00')];
    const b = [
      span('2026-12-29T09:00:00Z', '2026-12-29T13:00:00Z'),
      today('19:00', '23:00'),
    ];
    const now = at('2026-12-28T10:00:00Z');
    expect(meetTime(a, b, now, rules)).toEqual(at('2026-12-28T19:00:00Z'));
    expect(meetTime(b, a, now, rules)).toEqual(at('2026-12-28T19:00:00Z'));
    expect(meetTime([], b, now, rules)).toBeNull();
  });

  it('reads back-to-back hours as one window', () => {
    // 18-20 and 20-22 stored apart: 19:45 to 20:15 crosses the seam and still fits.
    const split = [today('18:00', '20:00'), today('20:00', '22:00')];
    expect(meetTime(split, evening, at('2026-12-28T18:45:00Z'), rules)).toEqual(
      at('2026-12-28T19:45:00Z'),
    );
  });

  it("keeps a half-hour zone's own slots", () => {
    // India, +05:30: the 19:00 local slot starts at 13:30 UTC.
    const both = [today('13:30', '16:30')];
    expect(meetTime(both, both, at('2026-12-28T09:00:00Z'), rules)).toEqual(
      at('2026-12-28T13:30:00Z'),
    );
  });

  it('follows the three config numbers', () => {
    const now = at('2026-12-28T19:10:00Z');
    const meet = (over: Partial<typeof rules>) =>
      meetTime(evening, evening, now, { ...rules, ...over });
    expect(meet({ meet_buffer_min: 90 })).toEqual(at('2026-12-28T20:45:00Z'));
    expect(meet({ meet_round_min: 30 })).toEqual(at('2026-12-28T20:30:00Z'));
    expect(meet({ date_length_min: 105 })).toEqual(at('2026-12-28T20:15:00Z'));
    expect(meet({ date_length_min: 106 })).toBeNull();
  });
});

describe('meetDay -- the Check-In day, 7am to 7am, in the viewer zone', () => {
  const berlin = 'Europe/Berlin';

  it('is today for a slot in the block holding the next full hour', () => {
    // 16:20 Berlin (CEST, +2) -> Today is the 7am block starting 22 Oct.
    const now = at('2026-10-22T14:20:00Z');
    expect(meetDay(at('2026-10-22T17:00:00Z'), now, berlin)).toBe('today');
  });

  it('counts 01:00 after midnight as tonight, not tomorrow', () => {
    const now = at('2026-10-22T19:00:00Z'); // 21:00 Berlin
    expect(meetDay(at('2026-10-22T23:00:00Z'), now, berlin)).toBe('today'); // 01:00
    expect(meetDay(at('2026-10-23T05:00:00Z'), now, berlin)).toBe('tomorrow'); // 07:00
  });

  it('rolls to the new day at 06:20, when the next full hour is 7am', () => {
    const now = at('2026-10-23T04:20:00Z'); // 06:20 Berlin
    expect(meetDay(at('2026-10-23T05:00:00Z'), now, berlin)).toBe('today'); // 07:00
    expect(meetDay(at('2026-10-24T05:00:00Z'), now, berlin)).toBe('tomorrow');
  });

  it('reads the wall clock on the night the clocks change', () => {
    // 29 Mar 2026, Berlin springs from 02:00 to 03:00. At 01:30 CET the next full hour is 03:00
    // CEST, still before 7am: Today is the block that started 28 Mar.
    const now = at('2026-03-29T00:30:00Z');
    expect(meetDay(at('2026-03-29T04:00:00Z'), now, berlin)).toBe('today'); // 06:00 CEST
    expect(meetDay(at('2026-03-29T05:00:00Z'), now, berlin)).toBe('tomorrow'); // 07:00 CEST
  });

  it('is computed in the zone the viewer sent', () => {
    const now = at('2026-10-22T20:00:00Z');
    const meet = at('2026-10-23T06:30:00Z');
    expect(meetDay(meet, now, 'Europe/Berlin')).toBe('tomorrow'); // 08:30 Berlin
    expect(meetDay(meet, now, 'America/New_York')).toBe('today'); // 02:30 New York
  });
});

describe('isTimeZone', () => {
  it('accepts IANA zones and refuses anything else', () => {
    expect(isTimeZone('Europe/Berlin')).toBe(true);
    expect(isTimeZone('UTC')).toBe(true);
    expect(isTimeZone('Mars/Olympus')).toBe(false);
    expect(isTimeZone('')).toBe(false);
    expect(isTimeZone(undefined)).toBe(false);
  });
});

import { retentionCutoff } from './retention';

describe('retentionCutoff (Date 03: a stored location is kept one year)', () => {
  it('is one calendar year earlier', () => {
    expect(
      retentionCutoff(new Date('2026-11-10T12:00:00Z')).toISOString(),
    ).toBe('2025-11-10T12:00:00.000Z');
  });

  it('clamps 29 February to 28 February', () => {
    expect(
      retentionCutoff(new Date('2028-02-29T09:30:00Z')).toISOString(),
    ).toBe('2027-02-28T09:30:00.000Z');
  });

  it('keeps the time of day to the millisecond', () => {
    expect(
      retentionCutoff(new Date('2027-06-15T12:00:00.123Z')).toISOString(),
    ).toBe('2026-06-15T12:00:00.123Z');
  });

  it('does not change the date it was given', () => {
    const now = new Date('2026-12-08T19:00:00Z');
    retentionCutoff(now);
    expect(now.toISOString()).toBe('2026-12-08T19:00:00.000Z');
  });
});

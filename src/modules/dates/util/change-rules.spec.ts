import { changeDeadline, cutoffPassed } from './change-rules';

const at = (iso: string) => new Date(iso);

describe('changeDeadline', () => {
  it('is 45 minutes before the binding time', () => {
    expect(changeDeadline(at('2026-11-17T19:00:00Z'))).toEqual(
      at('2026-11-17T18:15:00Z'),
    );
  });
});

describe('cutoffPassed', () => {
  const binding = at('2026-11-17T19:00:00Z');
  it('is open until meet - 0:45 and closed from it', () => {
    expect(cutoffPassed(binding, at('2026-11-17T18:14:59Z'))).toBe(false);
    expect(cutoffPassed(binding, at('2026-11-17T18:15:00Z'))).toBe(true);
    expect(cutoffPassed(binding, at('2026-11-17T20:00:00Z'))).toBe(true);
  });
});

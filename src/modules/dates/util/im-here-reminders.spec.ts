import {
  dueMeetRange,
  IM_HERE_REMINDER_KINDS,
  ImHereReminderKind,
  REMINDER_NOTIFICATION,
  reminderDue,
} from './im-here-reminders';

/** The ticket's sample date: meet 19:00, so the open push is due from 18:50 and the nudge from 19:05. */
const MEET = new Date('2026-12-08T19:00:00Z');
const t = (hms: string) => new Date(`2026-12-08T${hms}Z`);
const ms = (d: Date, n: number) => new Date(d.getTime() + n);
const { Open, Nudge } = ImHereReminderKind;

describe('reminderDue (R11: meet − 10 and meet + 5)', () => {
  it.each([
    ['18:49:59', false, false],
    ['18:50:00', true, false],
    ['19:00:00', true, false],
    ['19:04:59', true, false],
    ['19:05:00', false, true],
    ['19:29:59', false, true],
    ['19:30:00', false, false],
    ['20:00:00', false, false],
  ])('at %s: open %s, nudge %s', (hms, open, nudge) => {
    expect(reminderDue(Open, MEET, t(hms))).toBe(open);
    expect(reminderDue(Nudge, MEET, t(hms))).toBe(nudge);
  });

  it('is never due for both kinds at once', () => {
    for (let s = -20 * 60; s <= 40 * 60; s += 1) {
      const now = ms(MEET, s * 1000);
      expect(
        reminderDue(Open, MEET, now) && reminderDue(Nudge, MEET, now),
      ).toBe(false);
    }
  });

  it('the stored kind names and their notifications', () => {
    expect(IM_HERE_REMINDER_KINDS).toEqual(['open_push', 'nudge_push']);
    expect(REMINDER_NOTIFICATION).toEqual({
      open_push: 'date_im_here_open',
      nudge_push: 'date_im_here_nudge',
    });
  });
});

describe('dueMeetRange (the sweep’s query is reminderDue turned around)', () => {
  it('open at 19:00: meet after 18:55, at or before 19:10', () => {
    const r = dueMeetRange(Open, t('19:00:00'));
    expect(r.after.toISOString()).toBe('2026-12-08T18:55:00.000Z');
    expect(r.atOrBefore.toISOString()).toBe('2026-12-08T19:10:00.000Z');
  });

  it('nudge at 19:00: meet after 18:30, at or before 18:55', () => {
    const r = dueMeetRange(Nudge, t('19:00:00'));
    expect(r.after.toISOString()).toBe('2026-12-08T18:30:00.000Z');
    expect(r.atOrBefore.toISOString()).toBe('2026-12-08T18:55:00.000Z');
  });

  it.each([Open, Nudge])(
    '%s: a meet time is in the range exactly when reminderDue says so',
    (kind) => {
      const now = t('19:00:00');
      const { after, atOrBefore } = dueMeetRange(kind, now);
      for (let s = -45 * 60; s <= 45 * 60; s += 1) {
        const meet = ms(now, s * 1000);
        const inRange =
          meet.getTime() > after.getTime() &&
          meet.getTime() <= atOrBefore.getTime();
        expect(inRange).toBe(reminderDue(kind, meet, now));
      }
    },
  );
});

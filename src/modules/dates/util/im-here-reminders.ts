/**
 * The two I'm here reminders (Date 03, SHOWUP-211; spec R11), pure: which is due for a date at a
 * given moment. The sweep (`ImHereRemindersService`) sends each one once per person per date, only to
 * a person with no stored I'm here, and only while the date is still confirmed.
 */

/** The reminder kinds, as the `date_im_here_reminders.kind` column stores them. */
export enum ImHereReminderKind {
  /** At meet − 10, when the window opens: "You can tap I’m here". */
  Open = 'open_push',
  /** At meet + 5, for someone who still has not: "Are you there? Tap I’m here". */
  Nudge = 'nudge_push',
}

/** Every kind, in the order the sweep sends them. */
export const IM_HERE_REMINDER_KINDS: readonly ImHereReminderKind[] = [
  ImHereReminderKind.Open,
  ImHereReminderKind.Nudge,
];

const MINUTE = 60_000;

/**
 * When each kind is due, in minutes from the latest agreed meet time: from `from` (inclusive) until
 * `until` (exclusive). The open push stops where the nudge starts, so a sweep that was down at
 * meet − 10 never sends both at once; the nudge stops when the window closes at meet + 30.
 */
export const REMINDER_DUE: Record<
  ImHereReminderKind,
  { from: number; until: number }
> = {
  [ImHereReminderKind.Open]: { from: -10, until: 5 },
  [ImHereReminderKind.Nudge]: { from: 5, until: 30 },
};

/** The notification each kind sends (the catalog's type). */
export const REMINDER_NOTIFICATION = {
  [ImHereReminderKind.Open]: 'date_im_here_open',
  [ImHereReminderKind.Nudge]: 'date_im_here_nudge',
} as const;

/** Whether `kind` is due for a date meeting at `meetAt`, at `now`. */
export function reminderDue(
  kind: ImHereReminderKind,
  meetAt: Date,
  now: Date,
): boolean {
  const { from, until } = REMINDER_DUE[kind];
  const t = now.getTime() - meetAt.getTime();
  return t >= from * MINUTE && t < until * MINUTE;
}

/**
 * The meet times for which `kind` is due at `now`, for the sweep's query: a date is due when
 * `after < meet_at <= atOrBefore`. The same rule as `reminderDue`, turned around.
 */
export function dueMeetRange(
  kind: ImHereReminderKind,
  now: Date,
): { after: Date; atOrBefore: Date } {
  const { from, until } = REMINDER_DUE[kind];
  return {
    after: new Date(now.getTime() - until * MINUTE),
    atOrBefore: new Date(now.getTime() - from * MINUTE),
  };
}

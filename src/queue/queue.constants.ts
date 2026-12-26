import type { DefaultJobOptions } from 'bullmq';

/** Injection token for the shared ioredis client (used for health checks and ad-hoc Redis access). */
export const REDIS_CLIENT = Symbol('REDIS_CLIENT');

/** Queue names. One per kind of background chore. */
export const QUEUE_CHECK_IN_EXPIRY = 'check-in-expiry';

/** Date reminders (Epic 10, SHOWUP-69): one delayed job per date, fired shortly before it starts. */
export const QUEUE_DATE_REMINDERS = 'date-reminders';

/** Check-in expiry reminders (Epic 10, SHOWUP-70): one delayed job per check-in, before it ends. */
export const QUEUE_CHECK_IN_EXPIRY_NOTIFY = 'check-in-expiry-notify';

/** Like expiry (Search 03): closes open likes whose two Check-Ins have no meet hour left. */
export const QUEUE_LIKE_EXPIRY = 'like-expiry';

/** Coordinate unlock (Date 01): sends `coordinate_unlocked` at meet − 1:30, once per date. */
export const QUEUE_COORDINATE_UNLOCK = 'coordinate-unlock';

/** Change expiry (Date 05): expires change suggestions nobody answered by meet - 0:45, every minute. */
export const QUEUE_CHANGE_EXPIRY = 'change-expiry';
/** Date timeout (Date 09): closes a confirmed date nobody ended 2 h after its meet time, every minute. */
export const QUEUE_DATE_TIMEOUT = 'date-timeout';
/** Call-off expiry (Date 11): cancels, as the requester's, a call-off request nobody answered by the meet time, every minute. */
export const QUEUE_CALL_OFF_EXPIRY = 'call-off-expiry';
/**
 * Arrival retention (Date 03, SHOWUP-195 R14): deletes the OLD arrival check-ins older than a year, once
 * a day. The store is retired (SHOWUP-211) but its table is kept until a later cleanup drops it.
 */
export const QUEUE_ARRIVAL_RETENTION = 'arrival-retention';
/** I'm here reminders (Date 03, SHOWUP-211 R11): the meet − 10 and meet + 5 pushes, every minute. */
export const QUEUE_IM_HERE_REMINDERS = 'im-here-reminders';
/** I'm here retention (Date 03, SHOWUP-211): clears a stored point a year on, keeps the row; daily. */
export const QUEUE_IM_HERE_RETENTION = 'im-here-retention';

/**
 * Default options applied to every job (SHOWUP-94/95):
 *  - `attempts` + exponential `backoff`: a failed job is retried a few times, spaced further apart.
 *  - `removeOnComplete`: completed jobs are pruned so Redis does not fill up.
 *  - `removeOnFail`: failed jobs are kept (longer) so problems can be reviewed, then eventually pruned.
 */
export const DEFAULT_JOB_OPTIONS: DefaultJobOptions = {
  attempts: 3,
  backoff: { type: 'exponential', delay: 5000 },
  removeOnComplete: { count: 100, age: 86_400 }, // keep ~last 100 for a day
  removeOnFail: { count: 1_000, age: 604_800 }, // keep failures for a week
};

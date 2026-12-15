import type { INestApplication } from '@nestjs/common';

import { ImHereRemindersProcessor } from './../src/modules/dates/jobs/im-here-reminders.processor';

/**
 * Pauses THIS app's I'm here reminder worker (Date 03, SHOWUP-211) for a spec that asserts exact
 * pushes. The `im-here-reminders` scheduler lives in Redis across spec files and ticks every 60 s
 * (its first job at once), and a tick runs `sendDue(new Date())` through the very
 * `NotificationDispatchService` the spec spies on: a date whose meet time is in an open or nudge
 * range would gain `date_im_here_open` / `_nudge` pushes, or have its reminder claimed, in the
 * middle of an assertion. A spec that tests the sweep calls `sendDue` itself, with its own clock.
 *
 * The worker, not the queue: pausing the queue would persist in Redis for the next spec file.
 * Without `doNotWaitActive`, so a tick already running finishes before the spec's tests start.
 */
export async function pauseImHereReminders(
  app: INestApplication,
): Promise<void> {
  await app.get(ImHereRemindersProcessor, { strict: false }).worker.pause();
}

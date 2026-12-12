import { Processor, WorkerHost } from '@nestjs/bullmq';
import { Logger } from '@nestjs/common';
import { InjectDataSource } from '@nestjs/typeorm';
import { DataSource } from 'typeorm';

import { QUEUE_IM_HERE_RETENTION } from '../../../queue/queue.constants';
import { retentionCutoff } from '../util/retention';

/**
 * Clears the point and its accuracy of every I'm here stored before the cutoff and not cleared yet,
 * stamping `location_purged_at`. An UPDATE, never a DELETE: who, how, when and `met` stay.
 */
export const PURGE_EXPIRED_POINTS = `
  UPDATE "date_im_here" SET "location" = NULL, "accuracy_m" = NULL, "location_purged_at" = $2
   WHERE "created_at" < $1
     AND "location_purged_at" IS NULL
     AND ("location" IS NOT NULL OR "accuracy_m" IS NOT NULL)
  RETURNING "id"`;

/**
 * The I'm here retention sweep (Date 03, SHOWUP-211; ruling T1-2; ticket *Data and legal*: kept at
 * least a year for legal claims, then deleted). Once a day it deletes the stored POINT of every GPS
 * I'm here a year old or older; the row, the confirmed fact that feeds the show-up record, stays.
 *
 * The cutoff is a parameter, not `now()` in SQL, so a test controls the clock. Idempotent: a second
 * run finds nothing left to clear.
 */
@Processor(QUEUE_IM_HERE_RETENTION)
export class ImHereRetentionProcessor extends WorkerHost {
  private readonly logger = new Logger(ImHereRetentionProcessor.name);

  constructor(@InjectDataSource() private readonly db: DataSource) {
    super();
  }

  async process(): Promise<{ purged: number }> {
    const purged = await this.purgeExpired(new Date());
    if (purged > 0) {
      this.logger.log(`Cleared the location of ${purged} I'm here row(s)`);
    }
    return { purged };
  }

  /** Clears the points stored before `retentionCutoff(now)`; how many rows it cleared. */
  async purgeExpired(now: Date): Promise<number> {
    const cleared = await this.db.query<unknown>(PURGE_EXPIRED_POINTS, [
      retentionCutoff(now),
      now,
    ]);
    return rowsOf(cleared).length;
  }
}

/** The pg driver answers UPDATE ... RETURNING as `[rows, count]` or as rows; unwrap it. */
function rowsOf(result: unknown): unknown[] {
  if (Array.isArray(result) && Array.isArray(result[0])) {
    return result[0] as unknown[];
  }
  return (result ?? []) as unknown[];
}

import { Processor, WorkerHost } from '@nestjs/bullmq';
import { Logger } from '@nestjs/common';
import { InjectDataSource } from '@nestjs/typeorm';
import { DataSource } from 'typeorm';

import { QUEUE_ARRIVAL_RETENTION } from '../../../queue/queue.constants';
import { retentionCutoff } from '../util/retention';

/**
 * Worker for the arrival retention queue (Date 03, SHOWUP-195 R14): deletes the OLD arrival
 * check-ins, coordinates included, a year old or older. I'm here (SHOWUP-211) retired that store, but
 * its table is not dropped (irreversible, spec R1), so this sweep stays until a later cleanup drops
 * it: stored locations are still deleted after a year. Nothing else reads the table.
 *
 * The cutoff is a parameter, not `now()` in SQL, so a test controls the clock. Idempotent: a second
 * run finds nothing left to delete.
 */
@Processor(QUEUE_ARRIVAL_RETENTION)
export class ArrivalRetentionProcessor extends WorkerHost {
  private readonly logger = new Logger(ArrivalRetentionProcessor.name);

  constructor(@InjectDataSource() private readonly db: DataSource) {
    super();
  }

  async process(): Promise<{ deleted: number }> {
    const deleted = await this.deleteExpired(new Date());
    if (deleted > 0) {
      this.logger.log(`Deleted ${deleted} expired arrival check-in(s)`);
    }
    return { deleted };
  }

  /** Deletes the old check-ins stored before `retentionCutoff(now)`; how many rows went. */
  async deleteExpired(now: Date): Promise<number> {
    const removed = await this.db.query<unknown>(
      `DELETE FROM "date_arrival_check_ins" WHERE "checked_in_at" < $1 RETURNING "id"`,
      [retentionCutoff(now)],
    );
    return rowsOf(removed).length;
  }
}

/** The pg driver answers DELETE ... RETURNING as `[rows, count]` or as rows; unwrap it. */
function rowsOf(result: unknown): unknown[] {
  if (Array.isArray(result) && Array.isArray(result[0])) {
    return result[0] as unknown[];
  }
  return (result ?? []) as unknown[];
}

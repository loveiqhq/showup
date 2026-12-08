import { InjectQueue } from '@nestjs/bullmq';
import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { Queue } from 'bullmq';

import { QUEUE_IM_HERE_RETENTION } from '../../../queue/queue.constants';

/**
 * Registers the daily I'm here retention sweep (Date 03, SHOWUP-211; ruling T1-2), as the arrival
 * retention does. A stable scheduler id keeps it idempotent across restarts; a Redis blip at boot is
 * logged, not fatal.
 */
@Injectable()
export class ImHereRetentionScheduler implements OnModuleInit {
  private readonly logger = new Logger(ImHereRetentionScheduler.name);

  constructor(
    @InjectQueue(QUEUE_IM_HERE_RETENTION) private readonly queue: Queue,
  ) {}

  async onModuleInit(): Promise<void> {
    try {
      await this.queue.upsertJobScheduler(
        'im-here-retention-daily',
        { every: 86_400_000 },
        { name: 'purge-expired-points', data: {} },
      );
    } catch (error) {
      this.logger.warn(
        `Could not register the I'm here retention schedule: ${(error as Error).message}`,
      );
    }
  }
}

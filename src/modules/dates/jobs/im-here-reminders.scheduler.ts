import { InjectQueue } from '@nestjs/bullmq';
import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { Queue } from 'bullmq';

import { QUEUE_IM_HERE_REMINDERS } from '../../../queue/queue.constants';

/**
 * Registers the I'm here reminder sweep (Date 03, SHOWUP-211; R11): once a minute, like the +2 h
 * sweep. A stable scheduler id keeps it idempotent across restarts; a Redis blip at boot is logged.
 */
@Injectable()
export class ImHereRemindersScheduler implements OnModuleInit {
  private readonly logger = new Logger(ImHereRemindersScheduler.name);

  constructor(
    @InjectQueue(QUEUE_IM_HERE_REMINDERS) private readonly queue: Queue,
  ) {}

  async onModuleInit(): Promise<void> {
    try {
      await this.queue.upsertJobScheduler(
        'im-here-reminders-every-minute',
        { every: 60_000 },
        { name: 'send-due', data: {} },
      );
    } catch (error) {
      this.logger.warn(
        `Could not register the I'm here reminder schedule: ${(error as Error).message}`,
      );
    }
  }
}

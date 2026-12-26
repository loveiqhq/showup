import { InjectQueue } from '@nestjs/bullmq';
import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { Queue } from 'bullmq';

import { QUEUE_CALL_OFF_EXPIRY } from '../../../queue/queue.constants';

/**
 * Registers the recurring call-off expiry sweep (Date 11, SHOWUP-215): once a minute, like the
 * +2 h switch. A stable scheduler id keeps it idempotent across restarts, and a Redis blip at boot
 * is logged. The sweep is safe to run late or twice: each date is a locked, conditional cancel.
 */
@Injectable()
export class CallOffExpiryScheduler implements OnModuleInit {
  private readonly logger = new Logger(CallOffExpiryScheduler.name);

  constructor(
    @InjectQueue(QUEUE_CALL_OFF_EXPIRY) private readonly queue: Queue,
  ) {}

  async onModuleInit(): Promise<void> {
    try {
      await this.queue.upsertJobScheduler(
        'call-off-expiry-every-minute',
        { every: 60_000 },
        { name: 'expire-due', data: {} },
      );
    } catch (error) {
      this.logger.warn(
        `Could not register the call-off expiry schedule: ${(error as Error).message}`,
      );
    }
  }
}

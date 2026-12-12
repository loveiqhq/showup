import { Processor, WorkerHost } from '@nestjs/bullmq';

import { QUEUE_IM_HERE_REMINDERS } from '../../../queue/queue.constants';
import { ImHereRemindersService } from '../im-here-reminders.service';

/**
 * Worker for the I'm here reminders queue (Date 03, R11): `sendDue`, safe to retry (each reminder is
 * claimed by a unique row before it is pushed, so a retried run never sends one twice).
 */
@Processor(QUEUE_IM_HERE_REMINDERS)
export class ImHereRemindersProcessor extends WorkerHost {
  constructor(private readonly reminders: ImHereRemindersService) {
    super();
  }

  async process(): Promise<{ sent: number }> {
    return { sent: await this.reminders.sendDue() };
  }
}

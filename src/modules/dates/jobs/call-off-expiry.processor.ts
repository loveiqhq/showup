import { Processor, WorkerHost } from '@nestjs/bullmq';

import { QUEUE_CALL_OFF_EXPIRY } from '../../../queue/queue.constants';
import { CallOffService } from '../call-off.service';

/** Worker for the call-off expiry queue: `expireDue`, safe to retry (each date is a conditional cancel). */
@Processor(QUEUE_CALL_OFF_EXPIRY)
export class CallOffExpiryProcessor extends WorkerHost {
  constructor(private readonly callOffs: CallOffService) {
    super();
  }

  async process(): Promise<{ expired: number }> {
    return { expired: await this.callOffs.expireDue() };
  }
}

import { Processor, WorkerHost } from '@nestjs/bullmq';

import { QUEUE_DATE_TIMEOUT } from '../../../queue/queue.constants';
import { AccountGoneService } from '../account-gone.service';
import { DateTimeoutService } from '../date-timeout.service';

/**
 * Worker for the date timeout queue, safe to retry (each date is a conditional update). Dates whose
 * account is gone close first, so one past + 2 h is Date 12's and never a missed date (SHOWUP-219).
 */
@Processor(QUEUE_DATE_TIMEOUT)
export class DateTimeoutProcessor extends WorkerHost {
  constructor(
    private readonly timeouts: DateTimeoutService,
    private readonly gone: AccountGoneService,
  ) {
    super();
  }

  async process(): Promise<{ gone: number; closed: number }> {
    return {
      gone: await this.gone.closeOrphaned(),
      closed: await this.timeouts.closeDue(),
    };
  }
}

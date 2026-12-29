import { BullModule } from '@nestjs/bullmq';
import { Profile } from '../profiles/entities/profile.entity';
import { Match } from '../matching/entities/match.entity';
import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';

import {
  QUEUE_ARRIVAL_RETENTION,
  QUEUE_CHANGE_EXPIRY,
  QUEUE_COORDINATE_UNLOCK,
  QUEUE_CALL_OFF_EXPIRY,
  QUEUE_DATE_TIMEOUT,
  QUEUE_IM_HERE_REMINDERS,
  QUEUE_IM_HERE_RETENTION,
} from '../../queue/queue.constants';
import { AnalyticsModule } from '../analytics/analytics.module';
import { CheckInsModule } from '../check-ins/check-ins.module';
import { LocationModule } from '../location/location.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { PlacesModule } from '../places/places.module';
import { ImHereAnnouncer } from './im-here-announcer';
import { ImHereService } from './im-here.service';
import { ShowUpRecordService } from './show-up-record.service';
import { ImHereRemindersService } from './im-here-reminders.service';
import { DateImHereReminder } from './entities/date-im-here-reminder.entity';
import { ImHereRemindersProcessor } from './jobs/im-here-reminders.processor';
import { ImHereRemindersScheduler } from './jobs/im-here-reminders.scheduler';
import { ImHereRetentionProcessor } from './jobs/im-here-retention.processor';
import { ImHereRetentionScheduler } from './jobs/im-here-retention.scheduler';
import { DateImHere } from './entities/date-im-here.entity';
import { IceBreaker } from '../ice-breakers/ice-breaker.entity';
import { DatesController } from './dates.controller';
import { DatesService } from './dates.service';
import { ChangeSuggestionsService } from './change-suggestions.service';
import { DateChangeService } from './date-change.service';
import { DateChangeSuggestion } from './entities/date-change-suggestion.entity';
import { DateChatMessage } from './entities/date-chat-message.entity';
import { DateStatusChange } from './entities/date-status-change.entity';
import { DateEntity } from './entities/date.entity';
import { DateDiscomfortFlag } from './entities/date-discomfort-flag.entity';
import { DateEndService } from './date-end.service';
import { DateCancelService } from './date-cancel.service';
import { CallOffService } from './call-off.service';
import { CallOffExpiryProcessor } from './jobs/call-off-expiry.processor';
import { CallOffExpiryScheduler } from './jobs/call-off-expiry.scheduler';
import { DateCallOff } from './entities/date-call-off.entity';
import { ChangeExpiryProcessor } from './jobs/change-expiry.processor';
import { ChangeExpiryScheduler } from './jobs/change-expiry.scheduler';
import { CoordinateUnlockProcessor } from './jobs/coordinate-unlock.processor';
import { ArrivalRetentionProcessor } from './jobs/arrival-retention.processor';
import { ArrivalRetentionScheduler } from './jobs/arrival-retention.scheduler';
import { DateTimeoutProcessor } from './jobs/date-timeout.processor';
import { DateTimeoutScheduler } from './jobs/date-timeout.scheduler';
import { AccountGoneService } from './account-gone.service';
import { DateTimeoutService } from './date-timeout.service';
import { CoordinateUnlockScheduler } from './jobs/coordinate-unlock.scheduler';

/** Date scheduling & lifecycle (Epic 7), and the Date screen's unlock job (Date 01). */
@Module({
  imports: [
    TypeOrmModule.forFeature([
      DateEntity,
      DateStatusChange,
      DateChatMessage,
      DateImHere,
      DateImHereReminder,
      IceBreaker,
      DateChangeSuggestion,
      DateDiscomfortFlag,
      DateCallOff,
      Profile,
      Match,
    ]),
    BullModule.registerQueue({ name: QUEUE_COORDINATE_UNLOCK }),
    BullModule.registerQueue({ name: QUEUE_ARRIVAL_RETENTION }),
    BullModule.registerQueue({ name: QUEUE_CHANGE_EXPIRY }),
    BullModule.registerQueue({ name: QUEUE_DATE_TIMEOUT }),
    BullModule.registerQueue({ name: QUEUE_CALL_OFF_EXPIRY }),
    BullModule.registerQueue({ name: QUEUE_IM_HERE_REMINDERS }),
    BullModule.registerQueue({ name: QUEUE_IM_HERE_RETENTION }),
    CheckInsModule,
    LocationModule,
    AnalyticsModule,
    NotificationsModule,
    PlacesModule,
  ],
  controllers: [DatesController],
  providers: [
    DatesService,
    ImHereService,
    ShowUpRecordService,
    ImHereAnnouncer,
    ImHereRemindersService,
    ImHereRemindersScheduler,
    ImHereRemindersProcessor,
    DateChangeService,
    ChangeSuggestionsService,
    DateEndService,
    DateCancelService,
    CallOffService,
    CallOffExpiryScheduler,
    CallOffExpiryProcessor,
    AccountGoneService,
    DateTimeoutService,
    DateTimeoutScheduler,
    DateTimeoutProcessor,
    ChangeExpiryScheduler,
    ChangeExpiryProcessor,
    CoordinateUnlockScheduler,
    CoordinateUnlockProcessor,
    ArrivalRetentionScheduler,
    ArrivalRetentionProcessor,
    ImHereRetentionScheduler,
    ImHereRetentionProcessor,
  ],
  exports: [
    DatesService,
    ImHereService,
    ShowUpRecordService,
    DateChangeService,
    ChangeSuggestionsService,
    DateEndService,
    DateCancelService,
    CallOffService,
    AccountGoneService,
    DateTimeoutService,
  ],
})
export class DatesModule {}

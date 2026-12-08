import { BullModule } from '@nestjs/bullmq';
import { Profile } from '../profiles/entities/profile.entity';
import { Match } from '../matching/entities/match.entity';
import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';

import {
  QUEUE_ARRIVAL_RETENTION,
  QUEUE_CHANGE_EXPIRY,
  QUEUE_COORDINATE_UNLOCK,
  QUEUE_DATE_TIMEOUT,
} from '../../queue/queue.constants';
import { AnalyticsModule } from '../analytics/analytics.module';
import { CheckInsModule } from '../check-ins/check-ins.module';
import { LocationModule } from '../location/location.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { PlacesModule } from '../places/places.module';
import { ArrivalCheckInsService } from './arrival-check-ins.service';
import { ImHereService } from './im-here.service';
import { DateImHere } from './entities/date-im-here.entity';
import { IceBreaker } from '../ice-breakers/ice-breaker.entity';
import { DatesController } from './dates.controller';
import { DatesService } from './dates.service';
import { DateArrivalCheckIn } from './entities/date-arrival-check-in.entity';
import { ChangeSuggestionsService } from './change-suggestions.service';
import { DateChangeService } from './date-change.service';
import { DateChangeSuggestion } from './entities/date-change-suggestion.entity';
import { DateChatMessage } from './entities/date-chat-message.entity';
import { DateStatusChange } from './entities/date-status-change.entity';
import { DateEntity } from './entities/date.entity';
import { DateDiscomfortFlag } from './entities/date-discomfort-flag.entity';
import { DateEndService } from './date-end.service';
import { DateCancelService } from './date-cancel.service';
import { ChangeExpiryProcessor } from './jobs/change-expiry.processor';
import { ChangeExpiryScheduler } from './jobs/change-expiry.scheduler';
import { CoordinateUnlockProcessor } from './jobs/coordinate-unlock.processor';
import { ArrivalRetentionProcessor } from './jobs/arrival-retention.processor';
import { ArrivalRetentionScheduler } from './jobs/arrival-retention.scheduler';
import { DateTimeoutProcessor } from './jobs/date-timeout.processor';
import { DateTimeoutScheduler } from './jobs/date-timeout.scheduler';
import { DateTimeoutService } from './date-timeout.service';
import { CoordinateUnlockScheduler } from './jobs/coordinate-unlock.scheduler';

/** Date scheduling & lifecycle (Epic 7), and the Date screen's unlock job (Date 01). */
@Module({
  imports: [
    TypeOrmModule.forFeature([
      DateEntity,
      DateStatusChange,
      DateChatMessage,
      DateArrivalCheckIn,
      DateImHere,
      IceBreaker,
      DateChangeSuggestion,
      DateDiscomfortFlag,
      Profile,
      Match,
    ]),
    BullModule.registerQueue({ name: QUEUE_COORDINATE_UNLOCK }),
    BullModule.registerQueue({ name: QUEUE_ARRIVAL_RETENTION }),
    BullModule.registerQueue({ name: QUEUE_CHANGE_EXPIRY }),
    BullModule.registerQueue({ name: QUEUE_DATE_TIMEOUT }),
    CheckInsModule,
    LocationModule,
    AnalyticsModule,
    NotificationsModule,
    PlacesModule,
  ],
  controllers: [DatesController],
  providers: [
    DatesService,
    ArrivalCheckInsService,
    ImHereService,
    DateChangeService,
    ChangeSuggestionsService,
    DateEndService,
    DateCancelService,
    DateTimeoutService,
    DateTimeoutScheduler,
    DateTimeoutProcessor,
    ChangeExpiryScheduler,
    ChangeExpiryProcessor,
    CoordinateUnlockScheduler,
    CoordinateUnlockProcessor,
    ArrivalRetentionScheduler,
    ArrivalRetentionProcessor,
  ],
  exports: [
    DatesService,
    ArrivalCheckInsService,
    ImHereService,
    DateChangeService,
    ChangeSuggestionsService,
    DateEndService,
    DateCancelService,
    DateTimeoutService,
  ],
})
export class DatesModule {}

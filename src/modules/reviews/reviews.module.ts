import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';

import { AnalyticsModule } from '../analytics/analytics.module';
import { DateEntity } from '../dates/entities/date.entity';
import { CharmCount } from './entities/charm-count.entity';
import { DateReviewCharm } from './entities/date-review-charm.entity';
import { DateReviewFreeText } from './entities/date-review-free-text.entity';
import { DateReview } from './entities/date-review.entity';
import { ReviewBlockService } from './review-block.service';
import { ReviewsController } from './reviews.controller';
import { ReviewsService } from './reviews.service';

/**
 * Review 01, Rate the date (SHOWUP-203): the review store and `POST /dates/:id/review`. It reads the
 * date row but owns no date state, so it sits beside Dates rather than inside it (Date Screen imports
 * it for `reviewSent`, and Dates must not import Date Screen).
 */
@Module({
  imports: [
    TypeOrmModule.forFeature([
      DateEntity,
      DateReview,
      DateReviewFreeText,
      DateReviewCharm,
      CharmCount,
    ]),
    AnalyticsModule,
  ],
  controllers: [ReviewsController],
  providers: [ReviewsService, ReviewBlockService],
  exports: [ReviewsService, ReviewBlockService],
})
export class ReviewsModule {}

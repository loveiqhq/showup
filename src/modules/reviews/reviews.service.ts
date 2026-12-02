import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectDataSource } from '@nestjs/typeorm';
import { DataSource } from 'typeorm';

import { AnalyticsService } from '../analytics/analytics.service';
import { ratingSubmittedEvent } from '../analytics/events/review-events';
import { refusalException } from '../dates/date-end.service';
import { DateEntity } from '../dates/entities/date.entity';
import { DateStatus } from '../dates/util/date-lifecycle';
import {
  SubmitReviewDto,
  SubmitReviewResponseDto,
} from './dto/submit-review.dto';
import { DateReview } from './entities/date-review.entity';
import { checkNormalReview, type ReviewAnswers } from './util/review-rules';
import { reviewVariantOf } from './util/review-variant';

/** Dates that ended or were cancelled: a refusal there is "no review", not "not ended yet". */
const OVER: readonly DateStatus[] = [
  DateStatus.Ended,
  DateStatus.TimedOut,
  DateStatus.EndedInChat,
  DateStatus.Cancelled,
];

interface Stored {
  dateId: string;
  variant: string;
  endReason: string;
  answers: ReviewAnswers;
}

/**
 * Review 01, Rate the date (SHOWUP-203): the review store.
 *
 * ONE REVIEW PER PERSON PER DATE, IDEMPOTENT. A send runs in one transaction under a row lock on the
 * date (`SELECT ... FOR UPDATE`, as `DateEndService.end` does), so two taps and a retry after a lost
 * response serialise. The second answers success and stores nothing; the unique constraint on
 * `(date_id, user_id)` is the backstop behind the lock, and an insert it turns away is the same
 * success. What the person typed goes to its own table and is never read back here. `rating_submitted`
 * is sent once, after the commit, and only for a review this call stored.
 */
@Injectable()
export class ReviewsService {
  constructor(
    @InjectDataSource() private readonly db: DataSource,
    private readonly analytics: AnalyticsService,
  ) {}

  /**
   * Store the caller's review of the date. 404 for an unknown date; 409 with `not_on_date`,
   * `date_not_ended`, `review_not_required` (the variant carries no review) or
   * `review_variant_unsupported` (a variant a later ticket builds); 400 for an answer the shown
   * questions do not allow.
   */
  async submit(
    dateId: string,
    userId: string,
    dto: SubmitReviewDto,
  ): Promise<SubmitReviewResponseDto> {
    const stored = await this.db.transaction(async (em) => {
      const date = await em.findOne(DateEntity, {
        where: { id: dateId },
        lock: { mode: 'pessimistic_write' },
      });
      if (!date) throw new NotFoundException('Date not found');
      if (date.userAId !== userId && date.userBId !== userId) {
        throw refusalException('not_on_date', 'You are not part of this date');
      }
      const variant = reviewVariantOf(date, userId);
      if (variant === null) {
        throw OVER.includes(date.status)
          ? refusalException(
              'review_not_required',
              'This date carries no review for you',
            )
          : refusalException('date_not_ended', 'This date has not ended');
      }
      if (variant !== 'normal') {
        throw refusalException(
          'review_variant_unsupported',
          'This review is not available yet',
        );
      }
      // A retry, or a second tap: already sent is a success, and nothing is stored.
      if (await em.exists(DateReview, { where: { dateId, userId } })) {
        return null;
      }
      const checked = checkNormalReview(dto);
      if (!checked.ok) throw new BadRequestException(checked.message);
      const a = checked.answers;

      const inserted = await em.query<Array<{ id: string }>>(
        `INSERT INTO date_reviews
           (date_id, user_id, variant, end_reason, self_attendance, partner_attendance,
            met_at_place, met_at_time, vibe, charm_ids)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
         ON CONFLICT (date_id, user_id) DO NOTHING
         RETURNING id`,
        [
          dateId,
          userId,
          variant,
          date.endReason,
          a.selfAttendance,
          a.partnerAttendance,
          a.metAtPlace,
          a.metAtTime,
          a.vibe,
          a.charmIds,
        ],
      );
      const reviewId = inserted[0]?.id;
      // The unique constraint turned it away: the other writer's review stands.
      if (!reviewId) return null;

      if (a.metPlaceText !== null || a.metTime !== null) {
        await em.query(
          `INSERT INTO date_review_free_text (review_id, met_place_text, met_time_text)
           VALUES ($1, $2, $3)`,
          [reviewId, a.metPlaceText, a.metTime],
        );
      }
      if (a.charmIds.length > 0) {
        const receiverId =
          date.userAId === userId ? date.userBId : date.userAId;
        await em.query(
          `INSERT INTO date_review_charms (review_id, charm_id)
           SELECT $1, c FROM unnest($2::text[]) AS c`,
          [reviewId, a.charmIds],
        );
        await em.query(
          `INSERT INTO charm_counts (receiver_id, charm_id, count)
           SELECT $1, c, 1 FROM unnest($2::text[]) AS c
           ON CONFLICT (receiver_id, charm_id) DO UPDATE SET count = charm_counts.count + 1`,
          [receiverId, a.charmIds],
        );
      }
      return {
        dateId,
        variant,
        endReason: String(date.endReason),
        answers: a,
      } satisfies Stored;
    });

    if (stored) {
      // `track` catches its own failures (it never rejects), so `void` is safe, as in `DateEndService`.
      void this.analytics.trackServerEvent({
        userId,
        ...ratingSubmittedEvent({
          dateId: stored.dateId,
          variant: stored.variant,
          endReason: stored.endReason,
          answers: stored.answers,
        }),
      });
    }
    return { reviewSent: true };
  }

  /** Whether `userId` has sent their review of the date: the person's "review sent" state. */
  async sentFor(dateId: string, userId: string): Promise<boolean> {
    return this.db.getRepository(DateReview).exists({
      where: { dateId, userId },
    });
  }
}

import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';

import { REFUSAL_TEXT, refusalException } from '../dates/date-end.service';
import { DateEntity } from '../dates/entities/date.entity';
import { DateStatus } from '../dates/util/date-lifecycle';
import {
  isReviewBlocked,
  reviewBlockEnabled,
  type ReviewBlockRow,
} from './util/review-lock';

/**
 * The review block (Review 01, SHOWUP-203, Esma's D2): Search, Likes and Instant refuse a person who
 * has an ended date whose review they have not sent. Built and OFF: `REVIEW_BLOCK_ENABLED` is read on
 * every call, so with it off this does nothing and no query runs. It reads the review store, never the
 * date read (the ended outcome stops being returned after `ended/seen`), and keeps no state, so a
 * restart changes nothing.
 *
 * Deliberately NOT guarded: `GET /me/likes/open-count` (a badge number, no one else's state) and
 * `POST /me/search-coach/hide` (the viewer's own flag); neither is a use of Search or Likes.
 */
@Injectable()
export class ReviewBlockService {
  constructor(
    @InjectRepository(DateEntity)
    private readonly dates: Repository<DateEntity>,
    private readonly config: ConfigService,
  ) {}

  /** 409 `review_pending` for a blocked person; a no-op while the switch is off. */
  async assertNotBlocked(userId: string): Promise<void> {
    if (!reviewBlockEnabled(this.config.get<string>('REVIEW_BLOCK_ENABLED'))) {
      return;
    }
    if (await this.isBlocked(userId)) {
      throw refusalException('review_pending', REFUSAL_TEXT.review_pending);
    }
  }

  /**
   * One query: the person's ended and timed-out dates (the `user_a_id` / `user_b_id` indexes) with an
   * EXISTS on their own `date_reviews` row (the `(date_id, user_id)` unique index). No partial index:
   * a person has a handful of ended dates, so the existing ones already make this a few-row lookup.
   */
  async isBlocked(userId: string): Promise<boolean> {
    const { entities, raw } = await this.dates
      .createQueryBuilder('d')
      .addSelect(
        'EXISTS (SELECT 1 FROM date_reviews r WHERE r.date_id = d.id AND r.user_id = :userId)',
        'own_review_sent',
      )
      .where('(d.user_a_id = :userId OR d.user_b_id = :userId)')
      .andWhere('d.status IN (:...statuses)', {
        statuses: [DateStatus.Ended, DateStatus.TimedOut],
      })
      .setParameter('userId', userId)
      .getRawAndEntities<{ own_review_sent: boolean }>();
    const rows: ReviewBlockRow[] = entities.map((d, i) => ({
      userAId: d.userAId,
      userBId: d.userBId,
      status: d.status,
      endReason: d.endReason,
      endedById: d.endedById,
      cancelledById: d.cancelledById,
      penaltyPoints: d.penaltyPoints,
      ownReviewSent: raw[i].own_review_sent === true,
    }));
    return isReviewBlocked(rows, userId);
  }
}

import { Entity, PrimaryColumn } from 'typeorm';

/**
 * A charm one person sent, kept with the review that sent it for abuse handling only. Never returned
 * to anyone: the receiver sees `CharmCount`, never a giver.
 */
@Entity('date_review_charms')
export class DateReviewCharm {
  @PrimaryColumn({ name: 'review_id', type: 'uuid' })
  reviewId: string;

  @PrimaryColumn({ name: 'charm_id', type: 'varchar', length: 16 })
  charmId: string;
}

import { Column, Entity, PrimaryColumn } from 'typeorm';

/**
 * What a person TYPED in their review: where they met, and when. Internal only, read only when two
 * reviews contradict each other or a person reaches the suspension threshold (the ticket). No DTO, no
 * analytics event and no list query ever selects it; the one internal read belongs to the later
 * Show-up Rate check, not to this ticket.
 */
@Entity('date_review_free_text')
export class DateReviewFreeText {
  @PrimaryColumn({ name: 'review_id', type: 'uuid' })
  reviewId: string;

  @Column({ name: 'met_place_text', type: 'text', nullable: true })
  metPlaceText: string | null;

  @Column({ name: 'met_time_text', type: 'text', nullable: true })
  metTimeText: string | null;
}

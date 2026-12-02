import {
  Column,
  CreateDateColumn,
  Entity,
  Index,
  PrimaryGeneratedColumn,
  Unique,
  UpdateDateColumn,
} from 'typeorm';

/**
 * One person's review of one date (Review 01, SHOWUP-203). Unique per `(date_id, user_id)`: the row's
 * existence IS the person's "review sent" state, and `created_at` is when it became so. A question
 * that was not asked is NULL. What the person typed lives in `DateReviewFreeText`, never here.
 */
@Entity('date_reviews')
@Unique('UQ_date_reviews_date_user', ['dateId', 'userId'])
export class DateReview {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'date_id', type: 'uuid' })
  dateId: string;

  @Index('idx_date_reviews_user')
  @Column({ name: 'user_id', type: 'uuid' })
  userId: string;

  /** Registry section 47. */
  @Column({ type: 'varchar', length: 32 })
  variant: string;

  /** Registry section 43, as the date was ended. */
  @Column({ name: 'end_reason', type: 'varchar', length: 32 })
  endReason: string;

  @Column({ name: 'self_attendance', type: 'varchar', length: 16 })
  selfAttendance: string;

  @Column({ name: 'partner_attendance', type: 'varchar', length: 16 })
  partnerAttendance: string;

  @Column({ name: 'met_at_place', type: 'boolean', nullable: true })
  metAtPlace: boolean | null;

  @Column({ name: 'met_at_time', type: 'boolean', nullable: true })
  metAtTime: boolean | null;

  @Column({ type: 'varchar', length: 16, nullable: true })
  vibe: string | null;

  @Column({ name: 'charm_ids', type: 'text', array: true, default: '{}' })
  charmIds: string[];

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}

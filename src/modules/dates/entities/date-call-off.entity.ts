import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryGeneratedColumn,
} from 'typeorm';

import type {
  CallOffAnswer,
  CallOffAnswerEntry,
  MatchAgainAnswer,
} from '../util/call-off';

/**
 * The call-off request of one date (Date 11, SHOWUP-215; migration 1717000046000): ONE ROW PER DATE
 * EVER, so a second request is impossible whatever the answer was. The Match again columns are each
 * person's private answer, never read by the other person or sent in a response.
 */
@Entity('date_call_offs')
export class DateCallOff {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'date_id', type: 'uuid' })
  dateId: string;

  @Column({ name: 'requester_id', type: 'uuid' })
  requesterId: string;

  @Column({ name: 'requested_at', type: 'timestamptz' })
  requestedAt: Date;

  /** The agreed meet time when the request was made. Checks read the date's own live meet time. */
  @Column({ type: 'timestamptz' })
  deadline: Date;

  @Column({ type: 'varchar', length: 8, nullable: true })
  answer: CallOffAnswer | null;

  @Column({
    name: 'answer_entry',
    type: 'varchar',
    length: 16,
    nullable: true,
  })
  answerEntry: CallOffAnswerEntry | null;

  @Column({ name: 'answered_at', type: 'timestamptz', nullable: true })
  answeredAt: Date | null;

  /** Each person's stored I'm here at the Agree (a fact that stands). Null until an Agree. */
  @Column({ name: 'requester_checked_in', type: 'boolean', nullable: true })
  requesterCheckedIn: boolean | null;

  @Column({ name: 'partner_checked_in', type: 'boolean', nullable: true })
  partnerCheckedIn: boolean | null;

  @Column({
    name: 'requester_match_again',
    type: 'varchar',
    length: 3,
    nullable: true,
  })
  requesterMatchAgain: MatchAgainAnswer | null;

  @Column({
    name: 'partner_match_again',
    type: 'varchar',
    length: 3,
    nullable: true,
  })
  partnerMatchAgain: MatchAgainAnswer | null;

  /** Set when that person marked the outcome seen: the answer is final from then on. */
  @Column({
    name: 'requester_match_again_locked_at',
    type: 'timestamptz',
    nullable: true,
  })
  requesterMatchAgainLockedAt: Date | null;

  @Column({
    name: 'partner_match_again_locked_at',
    type: 'timestamptz',
    nullable: true,
  })
  partnerMatchAgainLockedAt: Date | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

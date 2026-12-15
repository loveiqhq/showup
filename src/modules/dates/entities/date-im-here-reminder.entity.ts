import {
  Column,
  CreateDateColumn,
  Entity,
  Index,
  PrimaryGeneratedColumn,
} from 'typeorm';

import { ImHereReminderKind } from '../util/im-here-reminders';

export { ImHereReminderKind };

/**
 * One I'm here reminder sent (Date 03, SHOWUP-211; R11; migration 1717000042000): the unique
 * `(date, user, kind)` makes each reminder go out at most once per person per date.
 */
@Entity('date_im_here_reminders')
@Index(
  'UQ_date_im_here_reminders_date_user_kind',
  ['dateId', 'userId', 'kind'],
  {
    unique: true,
  },
)
export class DateImHereReminder {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'date_id', type: 'uuid' })
  dateId: string;

  @Column({ name: 'user_id', type: 'uuid' })
  userId: string;

  @Column({
    type: 'enum',
    enum: ImHereReminderKind,
    enumName: 'im_here_reminder_kind',
  })
  kind: ImHereReminderKind;

  @CreateDateColumn({ name: 'sent_at', type: 'timestamptz' })
  sentAt: Date;
}

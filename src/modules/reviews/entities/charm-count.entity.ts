import { Column, Entity, PrimaryColumn } from 'typeorm';

/** How many times a person has been sent each charm (registry section 51). A count, never a giver. */
@Entity('charm_counts')
export class CharmCount {
  @PrimaryColumn({ name: 'receiver_id', type: 'uuid' })
  receiverId: string;

  @PrimaryColumn({ name: 'charm_id', type: 'varchar', length: 16 })
  charmId: string;

  @Column({ type: 'int', default: 0 })
  count: number;
}

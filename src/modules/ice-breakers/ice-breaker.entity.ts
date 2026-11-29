import { Column, CreateDateColumn, Entity, PrimaryColumn } from 'typeorm';

/**
 * One Match Mate ice-breaker question (Date 10). Columns keep the snake_case names the seed migration
 * and the handoff JSON use. Rows are retired with `active = false`, never deleted or reused.
 */
@Entity('ice_breakers')
export class IceBreaker {
  @PrimaryColumn({ type: 'varchar', length: 16 })
  id: string;

  @Column({ name: 'text_en', type: 'text' })
  text_en: string;

  @Column({ name: 'text_de', type: 'text', nullable: true })
  text_de: string | null;

  @Column({ type: 'boolean', default: true })
  active: boolean;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

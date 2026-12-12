import {
  Column,
  CreateDateColumn,
  Entity,
  Index,
  PrimaryGeneratedColumn,
} from 'typeorm';

import { ImHereMethod } from '../util/im-here';

export { ImHereMethod };

/** A GeoJSON point, longitude first. */
interface ImHerePoint {
  type: 'Point';
  coordinates: [number, number];
}

/**
 * One person's I'm here on one date (Date 03, SHOWUP-211; spec R1, migration 1717000041000). At most
 * one row per person per date. A stored row is a fact (*a fact stands*): it is never deleted or
 * changed to un-confirm anybody, and only `met` may turn from false to true. After a year the
 * retention sweep clears the point and its accuracy (`location_purged_at`); the row stays.
 *
 * Everything but the state is internal and `select: false`: the point and its accuracy (gps), the
 * scanned code's one-way id (scan) and the confirming person (partner) are never in a response, a
 * log, an event or a push.
 */
@Entity('date_im_here')
@Index('UQ_date_im_here_date_user', ['dateId', 'userId'], { unique: true })
export class DateImHere {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'date_id', type: 'uuid' })
  dateId: string;

  @Column({ name: 'user_id', type: 'uuid' })
  userId: string;

  @Column({ type: 'enum', enum: ImHereMethod, enumName: 'im_here_method' })
  method: ImHereMethod;

  /** The two met for a fact: a scan, or one confirmed the other ("{name} is here"). */
  @Column({ type: 'boolean', default: false })
  met: boolean;

  @Column({
    type: 'geography',
    spatialFeatureType: 'Point',
    srid: 4326,
    nullable: true,
    select: false,
  })
  location: ImHerePoint | null;

  @Column({
    name: 'accuracy_m',
    type: 'double precision',
    nullable: true,
    select: false,
  })
  accuracyM: number | null;

  /** For `scan`: a one-way id of the scanned code (never the code itself). */
  @Column({
    name: 'code_id',
    type: 'varchar',
    length: 32,
    nullable: true,
    select: false,
  })
  codeId: string | null;

  /** For `partner`: who tapped "{name} is here". */
  @Column({
    name: 'confirmed_by_id',
    type: 'uuid',
    nullable: true,
    select: false,
  })
  confirmedById: string | null;

  @Index('idx_date_im_here_created_at')
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;

  /**
   * When the retention sweep cleared `location` and `accuracy_m` (one year after `created_at`;
   * migration 1717000043000). The row, the confirmed fact, stays.
   */
  @Column({
    name: 'location_purged_at',
    type: 'timestamptz',
    nullable: true,
    select: false,
  })
  locationPurgedAt: Date | null;
}

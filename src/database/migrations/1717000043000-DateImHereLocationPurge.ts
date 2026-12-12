import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Date 03, I'm here: the stored point is kept one year, then deleted; the confirmed fact stays
 * (SHOWUP-211, ruling T1-2; ticket *Data and legal*).
 *
 * `location_purged_at` records when the retention sweep cleared a GPS row's `location` and
 * `accuracy_m`. The check that a GPS row carries its point is relaxed to allow exactly that: a GPS
 * row has a location, OR its location was purged. The row itself (who, how, when, `met`) is never
 * deleted: it feeds the show-up record.
 */
export class DateImHereLocationPurge1717000043000 implements MigrationInterface {
  name = 'DateImHereLocationPurge1717000043000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `ALTER TABLE "date_im_here" ADD COLUMN "location_purged_at" timestamptz;`,
    );
    await queryRunner.query(
      `ALTER TABLE "date_im_here" DROP CONSTRAINT "CHK_date_im_here_gps_location";`,
    );
    await queryRunner.query(`
      ALTER TABLE "date_im_here" ADD CONSTRAINT "CHK_date_im_here_gps_location"
        CHECK ("method" <> 'gps' OR "location" IS NOT NULL OR "location_purged_at" IS NOT NULL);
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `ALTER TABLE "date_im_here" DROP CONSTRAINT "CHK_date_im_here_gps_location";`,
    );
    // A purged point cannot be put back, so the old check holds for new rows only (NOT VALID): the
    // purged GPS rows stay, and stay without a point.
    await queryRunner.query(`
      ALTER TABLE "date_im_here" ADD CONSTRAINT "CHK_date_im_here_gps_location"
        CHECK ("method" <> 'gps' OR "location" IS NOT NULL) NOT VALID;
    `);
    await queryRunner.query(
      `ALTER TABLE "date_im_here" DROP COLUMN "location_purged_at";`,
    );
  }
}

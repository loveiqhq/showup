import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Date 07 rebuild (SHOWUP-214): Cancel my date stores where it started and the canceller's message,
 * and the penalty it used to cost is gone.
 *
 * `cancel_entry` is registry §55; a set value marks a cancel the outcome screens report, which is
 * what `penalty_points IS NOT NULL` meant, so every 198 cancel is backfilled as `cancel_link`
 * (it has no message: the other person's screen shows no quote card). `penalty_points` and
 * `cancel_change_requested` had no other reader and are dropped. Pair blocks keep their old
 * `red_link_cancel` reason: no data migration.
 */
export class DateCancelMyDate1717000045000 implements MigrationInterface {
  name = 'DateCancelMyDate1717000045000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TYPE "cancel_entry_enum" AS ENUM ('cancel_link', 'calloff_card', 'calloff_expired');
    `);
    await queryRunner.query(`
      ALTER TABLE "dates"
        ADD COLUMN "cancel_entry" "cancel_entry_enum",
        ADD COLUMN "cancel_message" text;
    `);
    await queryRunner.query(`
      UPDATE "dates" SET "cancel_entry" = 'cancel_link' WHERE "penalty_points" IS NOT NULL;
    `);
    await queryRunner.query(`
      ALTER TABLE "dates"
        DROP COLUMN "penalty_points",
        DROP COLUMN "cancel_change_requested";
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      ALTER TABLE "dates"
        ADD COLUMN "penalty_points" integer,
        ADD COLUMN "cancel_change_requested" boolean;
    `);
    // The reported cancels carried 10 points under the old rule; restore the marker the old reader used.
    await queryRunner.query(`
      UPDATE "dates" SET "penalty_points" = 10 WHERE "cancel_entry" IS NOT NULL;
    `);
    await queryRunner.query(`
      ALTER TABLE "dates"
        DROP COLUMN "cancel_message",
        DROP COLUMN "cancel_entry";
    `);
    await queryRunner.query(`DROP TYPE "cancel_entry_enum";`);
  }
}

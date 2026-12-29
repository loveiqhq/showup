import { MigrationInterface, QueryRunner } from 'typeorm';

/** Swaps `change_status` for one holding `values`. The two indexes that read the column are rebuilt round it. */
async function retype(
  queryRunner: QueryRunner,
  values: string,
  using: string,
): Promise<void> {
  await queryRunner.query(`
    DROP INDEX "UQ_date_change_suggestions_pending_kind";
    DROP INDEX "idx_date_change_suggestions_status_deadline";
    ALTER TYPE "change_status" RENAME TO "change_status_old";
    CREATE TYPE "change_status" AS ENUM (${values});
    ALTER TABLE "date_change_suggestions" ALTER COLUMN "status" DROP DEFAULT;
    ALTER TABLE "date_change_suggestions"
      ALTER COLUMN "status" TYPE "change_status" USING (${using})::"change_status";
    ALTER TABLE "date_change_suggestions" ALTER COLUMN "status" SET DEFAULT 'pending';
    DROP TYPE "change_status_old";
    CREATE UNIQUE INDEX "UQ_date_change_suggestions_pending_kind"
      ON "date_change_suggestions" ("date_id", "kind") WHERE "status" = 'pending';
    CREATE INDEX "idx_date_change_suggestions_status_deadline"
      ON "date_change_suggestions" ("status", "deadline");
  `);
}

/**
 * Date 05 update (SHOWUP-221): `kept` (Keep the original) and `retired`, and the launch clean-up that uses it.
 *
 * The clean-up is this migration, so it runs once, when the story ships: every place suggestion still open
 * is closed as retired. No event and no push. The rows stay as evidence; only their status changes.
 *
 * The type is rebuilt rather than added to: a value from `ADD VALUE` cannot be used in the transaction
 * that added it, and every pending migration runs in one.
 */
export class ChangeKeptAndRetired1717000048000 implements MigrationInterface {
  name = 'ChangeKeptAndRetired1717000048000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await retype(
      queryRunner,
      `'pending', 'agreed', 'kept', 'replaced', 'expired', 'retired'`,
      `"status"::text`,
    );
    await queryRunner.query(`
      UPDATE "date_change_suggestions" SET "status" = 'retired', "answered_at" = now()
       WHERE "kind" = 'place' AND "status" = 'pending';
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    // Both closed with the original staying, which is what `expired` says; its snapshot columns are filled to match.
    await queryRunner.query(`
      UPDATE "date_change_suggestions"
         SET "expired_at" = "answered_at", "answered_at" = NULL,
             "expired_binding_time" = "was_time", "expired_binding_place_name" = "was_place_name"
       WHERE "status" IN ('kept', 'retired');
    `);
    await retype(
      queryRunner,
      `'pending', 'agreed', 'replaced', 'expired'`,
      `CASE WHEN "status" IN ('kept', 'retired') THEN 'expired' ELSE "status"::text END`,
    );
  }
}

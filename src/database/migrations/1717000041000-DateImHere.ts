import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * The committed arrival check-ins, copied into `date_im_here` as `gps` facts: a date already running
 * keeps the fact that somebody was there. Exported so the e2e suite runs the very statement the
 * migration ran. The old rows are left as they are.
 */
export const COPY_COMMITTED_ARRIVALS = `
  INSERT INTO "date_im_here"
    ("date_id", "user_id", "method", "met", "location", "accuracy_m", "created_at")
  SELECT "date_id", "user_id", 'gps', false, "location", "accuracy_m", "checked_in_at"
    FROM "date_arrival_check_ins"
   WHERE "committed_at" IS NOT NULL
  ON CONFLICT ("date_id", "user_id") DO NOTHING
`;

/**
 * Date 03, I'm here (SHOWUP-211; spec R1).
 *
 * One row per person per date (unique `(date_id, user_id)`): HOW the I'm here was stored (`gps` ·
 * `scan` · `partner`, registry §52), when, and whether the two `met` for a fact (a scan or a
 * "{name} is here"). For `gps` the reported point and its accuracy; for `scan` a one-way id of the
 * scanned code; for `partner` the confirming person. Internal only: none of these columns ever leave
 * the server. A row is never deleted or changed to un-confirm a person; only `met` may turn true.
 *
 * The old `date_arrival_check_ins` table is NOT dropped (irreversible) and keeps its retention job,
 * so its stored locations are still deleted after a year; its committed rows are copied here.
 * `created_at` is indexed for a retention sweep of this table.
 */
export class DateImHere1717000041000 implements MigrationInterface {
  name = 'DateImHere1717000041000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `CREATE TYPE "im_here_method" AS ENUM ('gps', 'scan', 'partner');`,
    );
    await queryRunner.query(`
      CREATE TABLE "date_im_here" (
        "id"              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        "date_id"         uuid NOT NULL REFERENCES "dates"("id") ON DELETE CASCADE,
        "user_id"         uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "method"          "im_here_method" NOT NULL,
        "met"             boolean NOT NULL DEFAULT false,
        "location"        geography(Point, 4326),
        "accuracy_m"      double precision CHECK ("accuracy_m" >= 0),
        "code_id"         varchar(32),
        "confirmed_by_id" uuid REFERENCES "users"("id") ON DELETE SET NULL,
        "created_at"      timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT "CHK_date_im_here_gps_location"
          CHECK ("method" <> 'gps' OR "location" IS NOT NULL)
      );
    `);
    await queryRunner.query(`
      CREATE UNIQUE INDEX "UQ_date_im_here_date_user"
        ON "date_im_here" ("date_id", "user_id");
    `);
    await queryRunner.query(`
      CREATE INDEX "idx_date_im_here_created_at"
        ON "date_im_here" ("created_at");
    `);
    await queryRunner.query(COPY_COMMITTED_ARRIVALS);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `DROP INDEX IF EXISTS "idx_date_im_here_created_at";`,
    );
    await queryRunner.query(
      `DROP INDEX IF EXISTS "UQ_date_im_here_date_user";`,
    );
    await queryRunner.query(`DROP TABLE IF EXISTS "date_im_here";`);
    await queryRunner.query(`DROP TYPE IF EXISTS "im_here_method";`);
  }
}

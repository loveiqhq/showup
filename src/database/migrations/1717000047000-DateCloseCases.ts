import { MigrationInterface, QueryRunner } from 'typeorm';

const CASES = `'met', 'both', 'you', 'other', 'none', 'gone_before_meet', 'gone_here', 'gone_not_here'`;

/**
 * Date 09's five cases (SHOWUP-218) and Date 12, the other account blocked or deleted (SHOWUP-219).
 *
 * `a_end_case` / `b_end_case` hold what a date the server closed is for each person, written once at
 * the close: flow 10 may store an I'm here later, and that must not change the screen. Null on every
 * date a person ended. `date_end_reason_enum` gains `account_gone` (registry §43) and
 * `end_entry_enum` gains `account_closed` (§45).
 */
export class DateCloseCases1717000047000 implements MigrationInterface {
  name = 'DateCloseCases1717000047000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `ALTER TYPE "date_end_reason_enum" ADD VALUE IF NOT EXISTS 'account_gone';`,
    );
    await queryRunner.query(
      `ALTER TYPE "end_entry_enum" ADD VALUE IF NOT EXISTS 'account_closed';`,
    );
    await queryRunner.query(
      `CREATE TYPE "date_end_case_enum" AS ENUM (${CASES});`,
    );
    await queryRunner.query(`
      ALTER TABLE "dates"
        ADD COLUMN "a_end_case" "date_end_case_enum",
        ADD COLUMN "b_end_case" "date_end_case_enum";
    `);
    // Compared as text: a fresh database runs every migration in one transaction, where the enum value is not usable yet.
    // Dates already timed out get their case from the I'm heres they hold: nothing has written one after a close yet.
    await queryRunner.query(`
      WITH "f" AS (
        SELECT d."id",
               COALESCE(bool_or(h."met"), false) AS "met",
               COALESCE(bool_or(h."user_id" = d."user_a_id"), false) AS "a",
               COALESCE(bool_or(h."user_id" = d."user_b_id"), false) AS "b"
          FROM "dates" d LEFT JOIN "date_im_here" h ON h."date_id" = d."id"
         WHERE d."status"::text = 'timed_out'
         GROUP BY d."id"
      )
      UPDATE "dates" d
         SET "end_met_confirmed" = f."met",
             "a_end_case" = (CASE WHEN f."met" THEN 'met' WHEN f."a" AND f."b" THEN 'both'
                                  WHEN f."a" THEN 'you' WHEN f."b" THEN 'other' ELSE 'none' END)::"date_end_case_enum",
             "b_end_case" = (CASE WHEN f."met" THEN 'met' WHEN f."a" AND f."b" THEN 'both'
                                  WHEN f."b" THEN 'you' WHEN f."a" THEN 'other' ELSE 'none' END)::"date_end_case_enum"
        FROM "f" WHERE f."id" = d."id";
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      ALTER TABLE "dates" DROP COLUMN "a_end_case", DROP COLUMN "b_end_case";
      DROP TYPE "date_end_case_enum";
    `);
    // An account-gone date becomes `ended_in_chat`, the older state that also counts for neither: `ended`
    // with no reason would turn "doesn't count" into a missed date.
    await queryRunner.query(`
      UPDATE "dates"
         SET "status" = 'ended_in_chat', "end_reason" = NULL, "end_entry" = NULL,
             "a_end_seen_at" = COALESCE("a_end_seen_at", now()), "b_end_seen_at" = COALESCE("b_end_seen_at", now())
       WHERE "end_reason" = 'account_gone';
      UPDATE "dates" SET "end_entry" = NULL WHERE "end_entry" = 'account_closed';
    `);
    await queryRunner.query(`
      ALTER TABLE "dates" ALTER COLUMN "end_reason" TYPE text;
      DROP TYPE "date_end_reason_enum";
      CREATE TYPE "date_end_reason_enum" AS ENUM ('met', 'partner_no_show', 'uncomfortable', 'timed_out');
      ALTER TABLE "dates" ALTER COLUMN "end_reason" TYPE "date_end_reason_enum" USING "end_reason"::"date_end_reason_enum";
    `);
    await queryRunner.query(`
      ALTER TABLE "dates" ALTER COLUMN "end_entry" TYPE text;
      DROP TYPE "end_entry_enum";
      CREATE TYPE "end_entry_enum" AS ENUM ('end_date_bar', 'checkin_bar_link', 'report', 'auto_switch');
      ALTER TABLE "dates" ALTER COLUMN "end_entry" TYPE "end_entry_enum" USING "end_entry"::"end_entry_enum";
    `);
  }
}

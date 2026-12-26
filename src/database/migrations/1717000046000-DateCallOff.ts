import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Date 11, Call it off together (SHOWUP-215).
 *
 * `dates_status_enum` gains `called_off`: both agreed, the date counts for neither, the chat is
 * closed. `ADD VALUE` cannot be undone in Postgres, so `down` rebuilds the type as the earlier
 * migrations do, turning any `called_off` row into `cancelled` first.
 *
 * `date_call_offs` holds the request, ONE ROW PER DATE EVER (unique `date_id`): who asked, when, the
 * deadline (the agreed meet time at the request, a record: the expiry reads the live meet time), the answer (`agree` | `keep`) with where it was
 * given, and on an Agree both people's I'm here at that moment (a stored `date_im_here` row). It also
 * holds each person's private Match again answer, `requester_*` / `partner_*`, with the time it was
 * locked (when that person marked the outcome seen). The answers are internal: no response ever
 * carries the other person's.
 */
export class DateCallOff1717000046000 implements MigrationInterface {
  name = 'DateCallOff1717000046000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `ALTER TYPE "dates_status_enum" ADD VALUE IF NOT EXISTS 'called_off';`,
    );
    await queryRunner.query(`
      CREATE TABLE "date_call_offs" (
        "id"                                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        "date_id"                             uuid NOT NULL REFERENCES "dates"("id") ON DELETE CASCADE,
        "requester_id"                        uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "requested_at"                        timestamptz NOT NULL,
        "deadline"                            timestamptz NOT NULL,
        "answer"                              varchar(8) CHECK ("answer" IN ('agree', 'keep')),
        "answer_entry"                        varchar(16) CHECK ("answer_entry" IN ('chat', 'date_screen')),
        "answered_at"                         timestamptz,
        "requester_checked_in"                boolean,
        "partner_checked_in"                  boolean,
        "requester_match_again"               varchar(3) CHECK ("requester_match_again" IN ('yes', 'no')),
        "partner_match_again"                 varchar(3) CHECK ("partner_match_again" IN ('yes', 'no')),
        "requester_match_again_locked_at"     timestamptz,
        "partner_match_again_locked_at"       timestamptz,
        "created_at"                          timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT "CHK_date_call_offs_answer_pair"
          CHECK (("answer" IS NULL) = ("answered_at" IS NULL))
      );
    `);
    await queryRunner.query(
      `CREATE UNIQUE INDEX "UQ_date_call_offs_date" ON "date_call_offs" ("date_id");`,
    );
    // The expiry sweep starts from the requests nobody answered and joins their dates (it reads the
    // date's live meet time, not `deadline`, so a changed time moves the expiry).
    await queryRunner.query(`
      CREATE INDEX "idx_date_call_offs_open"
        ON "date_call_offs" ("date_id") WHERE "answer" IS NULL;
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP INDEX IF EXISTS "idx_date_call_offs_open";`);
    await queryRunner.query(`DROP INDEX IF EXISTS "UQ_date_call_offs_date";`);
    await queryRunner.query(`DROP TABLE "date_call_offs";`);
    await queryRunner.query(
      `UPDATE "dates" SET "status" = 'cancelled' WHERE "status" = 'called_off';`,
    );
    await queryRunner.query(`
      ALTER TABLE "dates" ALTER COLUMN "status" DROP DEFAULT;
      ALTER TABLE "dates" ALTER COLUMN "status" TYPE text;
      DROP TYPE "dates_status_enum";
      CREATE TYPE "dates_status_enum" AS ENUM ('confirmed', 'cancelled', 'completed', 'no_show_reported', 'disputed', 'ended_in_chat', 'ended', 'timed_out');
      ALTER TABLE "dates" ALTER COLUMN "status" TYPE "dates_status_enum" USING "status"::"dates_status_enum";
      ALTER TABLE "dates" ALTER COLUMN "status" SET DEFAULT 'confirmed';
    `);
  }
}

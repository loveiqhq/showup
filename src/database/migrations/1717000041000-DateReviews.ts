import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Review 01, Rate the date (SHOWUP-203): the review store.
 *
 * - `date_reviews`: ONE row per person per date (`UNIQUE (date_id, user_id)`, the idempotency backstop).
 *   The answers are typed columns, and a question that was not asked is NULL, never false. The value
 *   sets are registry sections 47 (variant), 43 (end_reason), 48 (attendance), 50 (vibe) and 51
 *   (charm ids), held as CHECKed varchars so a later review slice adds a value with a plain migration.
 *   `created_at` is when the person's state became "review sent".
 * - `date_review_free_text`: what the person TYPED (where, and when, they met). Kept apart so no DTO and
 *   no analytics read can reach it by accident: only the one internal read ever selects it. Never shown
 *   to the other person.
 * - `date_review_charms`: which charms a giver sent, for abuse handling only. Never returned.
 * - `charm_counts`: the count per charm on the RECEIVER, which is all a profile ever shows.
 *
 * Every table holds user data, so every foreign key cascades with the user or the date, as the
 * neighbouring date tables do. Nothing here is seeded.
 */
export class DateReviews1717000041000 implements MigrationInterface {
  name = 'DateReviews1717000041000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE "date_reviews" (
        "id"                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        "date_id"            uuid NOT NULL REFERENCES "dates"("id") ON DELETE CASCADE,
        "user_id"            uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "variant"            varchar(32) NOT NULL,
        "end_reason"         varchar(32) NOT NULL,
        "self_attendance"    varchar(16) NOT NULL,
        "partner_attendance" varchar(16) NOT NULL,
        "met_at_place"       boolean NULL,
        "met_at_time"        boolean NULL,
        "vibe"               varchar(16) NULL,
        "charm_ids"          text[] NOT NULL DEFAULT '{}',
        "created_at"         timestamptz NOT NULL DEFAULT now(),
        "updated_at"         timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT "UQ_date_reviews_date_user" UNIQUE ("date_id", "user_id"),
        CONSTRAINT "CHK_date_reviews_variant" CHECK ("variant" IN
          ('normal', 'claimed_no_show', 'claimed_discomfort', 'you_no_show', 'uncomfortable', 'unsafe')),
        CONSTRAINT "CHK_date_reviews_end_reason" CHECK ("end_reason" IN
          ('met', 'partner_no_show', 'uncomfortable', 'timed_out')),
        CONSTRAINT "CHK_date_reviews_self" CHECK ("self_attendance" IN ('on_time', 'late', 'no')),
        CONSTRAINT "CHK_date_reviews_partner" CHECK ("partner_attendance" IN ('on_time', 'late', 'no')),
        CONSTRAINT "CHK_date_reviews_vibe" CHECK ("vibe" IS NULL OR "vibe" IN
          ('see_again', 'no_spark', 'not_my_vibe'))
      );
    `);
    await queryRunner.query(
      `CREATE INDEX "idx_date_reviews_user" ON "date_reviews" ("user_id");`,
    );
    await queryRunner.query(`
      CREATE TABLE "date_review_free_text" (
        "review_id"      uuid PRIMARY KEY REFERENCES "date_reviews"("id") ON DELETE CASCADE,
        "met_place_text" text NULL,
        "met_time_text"  text NULL
      );
    `);
    await queryRunner.query(`
      CREATE TABLE "date_review_charms" (
        "review_id" uuid NOT NULL REFERENCES "date_reviews"("id") ON DELETE CASCADE,
        "charm_id"  varchar(16) NOT NULL,
        PRIMARY KEY ("review_id", "charm_id")
      );
    `);
    await queryRunner.query(`
      CREATE TABLE "charm_counts" (
        "receiver_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "charm_id"    varchar(16) NOT NULL,
        "count"       integer NOT NULL DEFAULT 0 CHECK ("count" >= 0),
        PRIMARY KEY ("receiver_id", "charm_id")
      );
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP TABLE "charm_counts"`);
    await queryRunner.query(`DROP TABLE "date_review_charms"`);
    await queryRunner.query(`DROP TABLE "date_review_free_text"`);
    await queryRunner.query(`DROP INDEX "idx_date_reviews_user"`);
    await queryRunner.query(`DROP TABLE "date_reviews"`);
  }
}

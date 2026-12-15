import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Date 03, the I'm here reminders (SHOWUP-211; spec R11).
 *
 * One row per reminder SENT: which date, to whom, which kind (`open_push` at meet − 10, `nudge_push`
 * at meet + 5). The unique `(date_id, user_id, kind)` is the "once" guard: the sweep claims a row
 * with `ON CONFLICT DO NOTHING` before it pushes, so two workers or two runs never send one twice.
 * Holds no location and no content; it goes with its date or its person.
 */
export class DateImHereReminders1717000042000 implements MigrationInterface {
  name = 'DateImHereReminders1717000042000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `CREATE TYPE "im_here_reminder_kind" AS ENUM ('open_push', 'nudge_push');`,
    );
    await queryRunner.query(`
      CREATE TABLE "date_im_here_reminders" (
        "id"      uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        "date_id" uuid NOT NULL REFERENCES "dates"("id") ON DELETE CASCADE,
        "user_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "kind"    "im_here_reminder_kind" NOT NULL,
        "sent_at" timestamptz NOT NULL DEFAULT now()
      );
    `);
    await queryRunner.query(`
      CREATE UNIQUE INDEX "UQ_date_im_here_reminders_date_user_kind"
        ON "date_im_here_reminders" ("date_id", "user_id", "kind");
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `DROP INDEX IF EXISTS "UQ_date_im_here_reminders_date_user_kind";`,
    );
    await queryRunner.query(`DROP TABLE IF EXISTS "date_im_here_reminders";`);
    await queryRunner.query(`DROP TYPE IF EXISTS "im_here_reminder_kind";`);
  }
}

import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Date 06 rebuild (SHOWUP-213, R7): what an end stored beyond the I'm here booleans.
 *
 * `end_met_confirmed` is whether the two met for a fact (a scan or "{name} is here") when the date
 * ended; `end_confirmed_partner` is whether this end inserted the other person's I'm here (Yes, we
 * met and Head out now confirm them). Date 08's rebuild reads both. Nullable: null on every date
 * Date 06 did not end (cancelled, ended in the chat, timed out, or ended before this migration).
 * `end_entry_enum` keeps `checkin_bar_link`: old rows hold it, only the client list drops it.
 */
export class DateEndReportFacts1717000044000 implements MigrationInterface {
  name = 'DateEndReportFacts1717000044000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      ALTER TABLE "dates"
        ADD COLUMN "end_met_confirmed" boolean,
        ADD COLUMN "end_confirmed_partner" boolean;
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      ALTER TABLE "dates"
        DROP COLUMN "end_confirmed_partner",
        DROP COLUMN "end_met_confirmed";
    `);
  }
}

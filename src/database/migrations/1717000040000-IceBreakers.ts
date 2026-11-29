import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Date 10, Match Mate (SHOWUP-201): the ice-breaker list the Date screen's card reads. The 40 seed rows
 * are written here, never read from a file at run time, so the migration is reproducible. Later edits
 * are new migrations: retire a question with `active = false`; never delete a row, never reuse an id.
 * `text_de` starts null for every row; the read falls back to English.
 * Only the INSERT is idempotent (`ON CONFLICT DO NOTHING`); `CREATE TABLE` is not. What stops a second run is
 * TypeORM's migrations table, not this file.
 */
const SEED: ReadonlyArray<readonly [id: string, textEn: string]> = [
  ['ib_001', 'What was the best part of your week so far?'],
  ['ib_002', "What's the last thing that made you laugh out loud?"],
  ['ib_003', "What's something small that instantly makes your day better?"],
  ['ib_004', 'If tomorrow were completely free, how would you spend it?'],
  ['ib_005', "What's your favourite way to spend a Sunday?"],
  ['ib_006', "What's a recent small win you're quietly proud of?"],
  ['ib_007', "What would your friends say you're the best at?"],
  ['ib_008', "What's something you're weirdly good at?"],
  ['ib_009', "What's the most useless talent you have?"],
  ['ib_010', 'What song do you know every single word of?'],
  ['ib_011', "What's your go-to comfort food?"],
  ['ib_012', "What's the best concert, show or match you've ever been to?"],
  ['ib_013', "Dogs, cats, or neither — and what's the story?"],
  ['ib_014', 'What were you obsessed with when you were ten?'],
  ['ib_015', 'What job did you want when you were little?'],
  ['ib_016', "What's a food you hated as a kid but love now?"],
  ['ib_017', "What's the most spontaneous thing you've ever done?"],
  ['ib_018', 'When were you last really lucky? What happened?'],
  ['ib_019', "What's a skill you'd love to have without having to practise?"],
  ['ib_020', 'Which fictional world would you move to, if you could?'],
  ['ib_021', "What's the best trip you've ever taken?"],
  ['ib_022', 'If flights were free, where would you go next?'],
  ['ib_023', "Where in this city would you take a friend who's visiting?"],
  [
    'ib_024',
    'If you could only order one thing here for the rest of the year, what would it be?',
  ],
  ['ib_025', "What's the best thing you've ever bought for under €20?"],
  ['ib_026', "What's a hobby you'd love to try but haven't yet?"],
  ['ib_027', "What's the nicest compliment you've ever received?"],
  [
    'ib_028',
    "What's a small kindness someone did for you that you still remember?",
  ],
  ['ib_029', 'What does a really good day look like for you?'],
  ['ib_030', 'When do you feel most like yourself?'],
  ['ib_031', 'What are you looking forward to this year?'],
  ['ib_032', "What's something you're learning at the moment?"],
  ['ib_033', "What's a risk you're glad you took?"],
  ['ib_034', "What's the best advice anyone has given you?"],
  ['ib_035', 'Who always manages to make you laugh?'],
  ['ib_036', 'What are you proud of that you rarely talk about?'],
  ['ib_037', "What's a tradition you love?"],
  ['ib_038', "What's a place that feels like home to you?"],
  ['ib_039', 'What would make this year a good one for you?'],
  ['ib_040', "What's something you'd happily talk about for hours?"],
];

export class IceBreakers1717000040000 implements MigrationInterface {
  name = 'IceBreakers1717000040000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE "ice_breakers" (
        "id" varchar(16) PRIMARY KEY,
        "text_en" text NOT NULL,
        "text_de" text NULL,
        "active" boolean NOT NULL DEFAULT true,
        "created_at" timestamptz NOT NULL DEFAULT now()
      )
    `);
    // Parameters, not interpolation: the questions carry apostrophes.
    const params: unknown[] = [];
    const values = SEED.map(([id, textEn], i) => {
      params.push(id, textEn, null, true);
      const n = i * 4;
      return `($${n + 1}, $${n + 2}, $${n + 3}, $${n + 4})`;
    });
    await queryRunner.query(
      `INSERT INTO "ice_breakers" ("id", "text_en", "text_de", "active") VALUES ${values.join(', ')} ON CONFLICT ("id") DO NOTHING`,
      params,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP TABLE "ice_breakers"`);
  }
}

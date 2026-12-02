import { QueryRunner } from 'typeorm';

import { DateReviews1717000041000 } from './migrations/1717000041000-DateReviews';

function recorder() {
  const sql: string[] = [];
  const runner = {
    query: (q: string) => {
      sql.push(q);
      return Promise.resolve();
    },
  } as unknown as QueryRunner;
  return { sql, runner };
}

describe('DateReviews migration (SHOWUP-203)', () => {
  it('creates the four tables, one review per person per date, free text apart', async () => {
    const { sql, runner } = recorder();
    await new DateReviews1717000041000().up(runner);
    const all = sql.join('\n');
    for (const table of [
      'date_reviews',
      'date_review_free_text',
      'date_review_charms',
      'charm_counts',
    ]) {
      expect(all).toContain(`CREATE TABLE "${table}"`);
    }
    expect(all).toMatch(/UNIQUE \("date_id", "user_id"\)/);
    // The typed text is not a column of the review row.
    const review = sql.find((q) => q.includes('CREATE TABLE "date_reviews"'))!;
    expect(review).not.toMatch(/text"|_text/);
    expect(all).toMatch(
      /"date_review_free_text"[\s\S]*met_place_text[\s\S]*met_time_text/,
    );
    // Seeds nothing: user data only.
    expect(all).not.toMatch(/INSERT INTO/);
  });

  it('is reversible: down drops every table up created, children first', async () => {
    const { sql, runner } = recorder();
    await new DateReviews1717000041000().down(runner);
    const dropped = sql
      .map((q) => /DROP TABLE "(\w+)"/.exec(q)?.[1])
      .filter(Boolean);
    expect(dropped).toEqual([
      'charm_counts',
      'date_review_charms',
      'date_review_free_text',
      'date_reviews',
    ]);
  });
});

import { readFileSync } from 'fs';
import { join } from 'path';
import { QueryRunner } from 'typeorm';

import { IceBreakers1717000040000 } from './migrations/1717000040000-IceBreakers';

interface Row {
  id: string;
  text_en: string;
  text_de: string | null;
  active: boolean;
}

const handoff: { ice_breakers: Row[] } = JSON.parse(
  readFileSync(
    join(__dirname, '../../design_handoff_showup/date/ice-breakers.json'),
    'utf8',
  ),
);

/** Runs `up` against a recording runner and returns each query with its parameters. */
async function runUp() {
  const calls: { sql: string; params?: unknown[] }[] = [];
  const runner = {
    query: (sql: string, params?: unknown[]) => {
      calls.push({ sql, params });
      return Promise.resolve();
    },
  } as unknown as QueryRunner;
  await new IceBreakers1717000040000().up(runner);
  return calls;
}

/** The seed rows the migration inserts, read back from its INSERT parameters. */
async function seededRows(): Promise<Row[]> {
  const insert = (await runUp()).find((c) =>
    /INSERT INTO "ice_breakers"/.test(c.sql),
  );
  if (!insert?.params) throw new Error('migration has no parameterised INSERT');
  const p = insert.params;
  const rows: Row[] = [];
  for (let i = 0; i < p.length; i += 4) {
    rows.push({
      id: p[i] as string,
      text_en: p[i + 1] as string,
      text_de: p[i + 2] as string | null,
      active: p[i + 3] as boolean,
    });
  }
  return rows;
}

describe('IceBreakers migration seed', () => {
  it('has the 40 handoff questions', () => {
    expect(handoff.ice_breakers).toHaveLength(40);
  });

  it("inserts exactly the handoff JSON's rows (ids, texts, text_de, active)", async () => {
    expect(await seededRows()).toEqual(handoff.ice_breakers);
  });

  it('keeps the rows in id order with no duplicates', async () => {
    const ids = (await seededRows()).map((r) => r.id);
    expect(ids).toEqual([...ids].sort());
    expect(new Set(ids).size).toBe(ids.length);
  });

  it('creates the table first and inserts with ON CONFLICT DO NOTHING', async () => {
    const calls = await runUp();
    expect(calls[0].sql).toMatch(/CREATE TABLE "ice_breakers"/);
    expect(calls[1].sql).toMatch(/ON CONFLICT \("id"\) DO NOTHING/);
  });

  it('drops the table on down', async () => {
    const sql: string[] = [];
    await new IceBreakers1717000040000().down({
      query: (s: string) => {
        sql.push(s);
        return Promise.resolve();
      },
    } as unknown as QueryRunner);
    expect(sql).toEqual(['DROP TABLE "ice_breakers"']);
  });
});

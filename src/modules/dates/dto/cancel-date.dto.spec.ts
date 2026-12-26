import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';

import { CancelDateDto } from './date.dto';

const check = async (body: object) => {
  const dto = plainToInstance(CancelDateDto, body);
  return { dto, errors: await validate(dto) };
};

describe('CancelDateDto (Date 07, SHOWUP-214, R3)', () => {
  it('accepts exactly 20 and exactly 300 characters', async () => {
    expect((await check({ message: 'a'.repeat(20) })).errors).toHaveLength(0);
    expect((await check({ message: 'a'.repeat(300) })).errors).toHaveLength(0);
  });

  it('trims before it counts: 19 plus spaces is refused, 20 padded is kept trimmed', async () => {
    expect(
      (await check({ message: `  ${'a'.repeat(19)}      ` })).errors,
    ).not.toHaveLength(0);
    const padded = await check({ message: `   ${'a'.repeat(20)}   ` });
    expect(padded.errors).toHaveLength(0);
    expect(padded.dto.message).toBe('a'.repeat(20));
  });

  it('refuses a NUL, which Postgres text cannot store (a 400, never a 500)', async () => {
    expect(
      (await check({ message: `${'a'.repeat(20)}\u0000` })).errors,
    ).not.toHaveLength(0);
  });

  it('refuses 301 trimmed characters', async () => {
    expect((await check({ message: 'a'.repeat(301) })).errors).not.toHaveLength(
      0,
    );
  });

  it('counts UTF-16 code units, not code points: ten emoji are 20, a hundred and fifty-one are 302', async () => {
    expect((await check({ message: '\u{1F600}'.repeat(10) })).errors).toEqual(
      [],
    );
    expect(
      (await check({ message: '\u{1F600}'.repeat(9) })).errors,
    ).not.toHaveLength(0);
    expect((await check({ message: '\u{1F600}'.repeat(150) })).errors).toEqual(
      [],
    );
    expect(
      (await check({ message: '\u{1F600}'.repeat(151) })).errors,
    ).not.toHaveLength(0);
  });

  it('requires a message, and accepts only cancel_link and calloff_card as entry', async () => {
    expect((await check({})).errors).not.toHaveLength(0);
    expect((await check({ message: 42 })).errors).not.toHaveLength(0);
    for (const entry of ['cancel_link', 'calloff_card']) {
      expect(
        (await check({ message: 'a'.repeat(20), entry })).errors,
      ).toHaveLength(0);
    }
    // From the declined call-off card the server sends the chat message itself, so a short body passes.
    expect(
      (await check({ message: 'short', entry: 'calloff_card' })).errors,
    ).toHaveLength(0);
    expect(
      (await check({ message: 'short', entry: 'cancel_link' })).errors,
    ).not.toHaveLength(0);
    for (const entry of ['calloff_expired', 'other']) {
      expect(
        (await check({ message: 'a'.repeat(20), entry })).errors,
      ).not.toHaveLength(0);
    }
  });
});

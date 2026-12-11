import { createHmac } from 'crypto';

import {
  IM_HERE_CODE_DEV_SECRET,
  IM_HERE_CODE_LENGTH,
  imHereCodeSecret,
  issueImHereCode,
  readImHereCode,
} from './im-here-code';

/**
 * The I'm here code (Date 03, SHOWUP-211; spec R8): a compact signed token, version + date id +
 * issuing user id + expiry, then a 16-byte truncated HMAC-SHA256. Never a location.
 */
const SECRET = 'a-test-secret-that-is-long-enough-1234567890';
const DATE_ID = '7f9c2ba4-e88f-41ea-adc1-0242ac120002';
const USER_ID = '0d1c8b7e-2a3f-4b5c-9d6e-7f8091a2b3c4';
const EXPIRES = new Date('2026-12-08T21:00:00Z');
const BEFORE = new Date('2026-12-08T19:00:00Z');
const claims = { dateId: DATE_ID, userId: USER_ID, expiresAt: EXPIRES };

const flip = (token: string, at: number) => {
  const chars = token.split('');
  chars[at] = chars[at] === 'A' ? 'B' : 'A';
  return chars.join('');
};

describe('issueImHereCode', () => {
  it('is a compact base64url token of a fixed length', () => {
    const code = issueImHereCode(claims, SECRET);
    expect(code).toMatch(/^[A-Za-z0-9_-]+$/);
    expect(code).toHaveLength(IM_HERE_CODE_LENGTH);
    expect(IM_HERE_CODE_LENGTH).toBeLessThanOrEqual(72);
  });

  it('is the same token for the same claims (deterministic)', () => {
    expect(issueImHereCode(claims, SECRET)).toBe(
      issueImHereCode(claims, SECRET),
    );
  });

  it('differs per person, per date, per expiry and per secret', () => {
    const code = issueImHereCode(claims, SECRET);
    const others = [
      issueImHereCode(
        { ...claims, userId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' },
        SECRET,
      ),
      issueImHereCode(
        { ...claims, dateId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb' },
        SECRET,
      ),
      issueImHereCode(
        { ...claims, expiresAt: new Date(EXPIRES.getTime() + 60_000) },
        SECRET,
      ),
      issueImHereCode(claims, `${SECRET}-other`),
    ];
    for (const other of others) expect(other).not.toBe(code);
  });

  it('never holds a location: only the version, the two ids, the expiry and the MAC', () => {
    const bytes = Buffer.from(issueImHereCode(claims, SECRET), 'base64url');
    expect(bytes).toHaveLength(1 + 16 + 16 + 4 + 16);
    expect(bytes[0]).toBe(1);
    expect(bytes.subarray(1, 17).toString('hex')).toBe(
      DATE_ID.replace(/-/g, ''),
    );
    expect(bytes.subarray(17, 33).toString('hex')).toBe(
      USER_ID.replace(/-/g, ''),
    );
    expect(bytes.readUInt32BE(33)).toBe(EXPIRES.getTime() / 1000);
  });

  it('refuses ids that are not uuids, an expiry out of range and an empty secret', () => {
    expect(() =>
      issueImHereCode({ ...claims, dateId: 'not-a-uuid' }, SECRET),
    ).toThrow();
    expect(() =>
      issueImHereCode({ ...claims, expiresAt: new Date(Number.NaN) }, SECRET),
    ).toThrow();
    expect(() =>
      issueImHereCode({ ...claims, expiresAt: new Date(-1000) }, SECRET),
    ).toThrow();
    expect(() => issueImHereCode(claims, '')).toThrow();
  });
});

describe('readImHereCode', () => {
  const code = issueImHereCode(claims, SECRET);

  it('reads back the claims of a valid code, with a stable code id', () => {
    const read = readImHereCode(code, SECRET, BEFORE);
    expect(read).toEqual({
      ok: true,
      claims: { dateId: DATE_ID, userId: USER_ID, expiresAt: EXPIRES },
      codeId: expect.stringMatching(/^[0-9a-f]{32}$/),
    });
    const again = readImHereCode(code, SECRET, BEFORE);
    expect(again.ok && read.ok && again.codeId === read.codeId).toBe(true);
  });

  it('the code id is not the token, nor any part of it', () => {
    const read = readImHereCode(code, SECRET, BEFORE);
    if (!read.ok) throw new Error('expected a valid code');
    const hex = Buffer.from(code, 'base64url').toString('hex');
    expect(hex).not.toContain(read.codeId);
    expect(code).not.toContain(read.codeId);
  });

  it('accepts a code until its expiry and refuses it from then on', () => {
    const justBefore = new Date(EXPIRES.getTime() - 1);
    expect(readImHereCode(code, SECRET, justBefore).ok).toBe(true);
    expect(readImHereCode(code, SECRET, EXPIRES)).toEqual({
      ok: false,
      reason: 'expired',
    });
  });

  it('refuses a code signed with another secret', () => {
    const forged = issueImHereCode(
      claims,
      'another-secret-entirely-1234567890',
    );
    expect(readImHereCode(forged, SECRET, BEFORE)).toEqual({
      ok: false,
      reason: 'signature',
    });
  });

  it('refuses any changed byte: a claim or the MAC', () => {
    for (const at of [3, 25, 46, 50, 60, 70]) {
      const read = readImHereCode(flip(code, at), SECRET, BEFORE);
      expect(read.ok).toBe(false);
    }
  });

  it('refuses a token re-signed with a swapped user id but the old MAC', () => {
    const bytes = Buffer.from(code, 'base64url');
    Buffer.from('aaaaaaaaaaaa4aaa8aaaaaaaaaaaaaaa', 'hex').copy(bytes, 17);
    const swapped = bytes.toString('base64url');
    expect(readImHereCode(swapped, SECRET, BEFORE)).toEqual({
      ok: false,
      reason: 'signature',
    });
  });

  it('refuses an unknown version even with a valid MAC over it', () => {
    const bytes = Buffer.from(code, 'base64url');
    bytes[0] = 2;
    // nosemgrep: javascript.lang.security.audit.hardcoded-hmac-key.hardcoded-hmac-key -- a test vector, not a secret
    const mac = createHmac('sha256', SECRET)
      .update('showup.im-here.v1')
      .update(bytes.subarray(0, 37))
      .digest()
      .subarray(0, 16);
    mac.copy(bytes, 37);
    expect(readImHereCode(bytes.toString('base64url'), SECRET, BEFORE)).toEqual(
      { ok: false, reason: 'version' },
    );
  });

  it.each([
    ['empty', ''],
    ['too short', code.slice(0, -1)],
    ['too long', `${code}A`],
    ['not base64url', `${code.slice(0, -1)}+`],
    ['padding', `${code.slice(0, -1)}=`],
    ['whitespace', ` ${code.slice(1)}`],
    ['a URL', 'https://example.com/some/path/that/is/not/a/code/at/all/xyz12'],
    ['a JSON blob', JSON.stringify({ dateId: DATE_ID })],
  ])('refuses a malformed code: %s', (_, token) => {
    expect(readImHereCode(token, SECRET, BEFORE)).toEqual({
      ok: false,
      reason: 'malformed',
    });
  });

  it('refuses a non-canonical encoding of the same bytes', () => {
    // The last base64url char of a 53-byte token carries 2 unused bits; set one.
    const last = code[code.length - 1];
    const alphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
    const idx = alphabet.indexOf(last);
    const sibling = alphabet[idx ^ 1];
    const odd = code.slice(0, -1) + sibling;
    expect(Buffer.from(odd, 'base64url')).toEqual(
      Buffer.from(code, 'base64url'),
    );
    expect(readImHereCode(odd, SECRET, BEFORE)).toEqual({
      ok: false,
      reason: 'malformed',
    });
  });

  it('refuses a value that is not a string', () => {
    expect(readImHereCode(42 as unknown as string, SECRET, BEFORE)).toEqual({
      ok: false,
      reason: 'malformed',
    });
  });

  it('refuses everything with an empty secret', () => {
    expect(readImHereCode(code, '', BEFORE)).toEqual({
      ok: false,
      reason: 'signature',
    });
  });
});

describe('imHereCodeSecret (IM_HERE_CODE_SECRET)', () => {
  it('uses the configured secret, trimmed', () => {
    expect(
      imHereCodeSecret({ secret: `  ${SECRET} `, nodeEnv: 'production' }),
    ).toBe(SECRET);
    expect(imHereCodeSecret({ secret: SECRET, nodeEnv: 'local' })).toBe(SECRET);
  });

  it('falls back to a dev-only secret for local and test only', () => {
    for (const nodeEnv of ['local', 'test']) {
      expect(imHereCodeSecret({ secret: undefined, nodeEnv })).toBe(
        IM_HERE_CODE_DEV_SECRET,
      );
      expect(imHereCodeSecret({ secret: '  ', nodeEnv })).toBe(
        IM_HERE_CODE_DEV_SECRET,
      );
    }
  });

  it('throws without a secret everywhere else, an unknown or missing NODE_ENV included (fail closed)', () => {
    for (const nodeEnv of [
      'production',
      'staging',
      'development',
      'prod',
      '',
      undefined,
    ]) {
      expect(() => imHereCodeSecret({ secret: undefined, nodeEnv })).toThrow(
        /IM_HERE_CODE_SECRET/,
      );
      expect(() => imHereCodeSecret({ secret: '', nodeEnv })).toThrow(
        /IM_HERE_CODE_SECRET/,
      );
    }
  });
});

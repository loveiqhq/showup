import { createHash, createHmac, timingSafeEqual } from 'crypto';

/**
 * The I'm here code (Date 03, SHOWUP-211; spec R8). The QR one person shows and the other scans: a
 * compact signed token, so the server needs no table of issued codes.
 *
 *   byte 0       version (1)
 *   bytes 1-16   the date id (uuid, 16 raw bytes)
 *   bytes 17-32  the issuing user's id (uuid, 16 raw bytes)
 *   bytes 33-36  expiry, whole seconds since the epoch (uint32, big-endian): the date's end
 *   bytes 37-52  HMAC-SHA256 over a context label and bytes 0-36, truncated to 16 bytes
 *
 * 53 bytes, base64url without padding: 71 characters, a version-5 QR at error level M. It never
 * holds a location. The MAC is compared in constant time. A code is accepted only for the OTHER
 * participant of the SAME date, which the service checks against the claims read here.
 */

export const IM_HERE_CODE_VERSION = 1;
/** Characters in every code (53 bytes, base64url, no padding). */
export const IM_HERE_CODE_LENGTH = 71;
/** Used only when NODE_ENV is local or test and `IM_HERE_CODE_SECRET` is unset. */
export const IM_HERE_CODE_DEV_SECRET =
  'showup-im-here-code-dev-only-secret-never-for-production';

const CONTEXT = 'showup.im-here.v1';
const UUID_BYTES = 16;
const PAYLOAD_BYTES = 1 + UUID_BYTES + UUID_BYTES + 4;
const MAC_BYTES = 16;
const TOKEN_BYTES = PAYLOAD_BYTES + MAC_BYTES;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const BASE64URL = new RegExp(`^[A-Za-z0-9_-]{${IM_HERE_CODE_LENGTH}}$`);

/** What a code says: whose it is, for which date, until when. */
export interface ImHereCodeClaims {
  dateId: string;
  userId: string;
  expiresAt: Date;
}

/** Why a code was refused. Every reason is the same `bad_code` to the caller. */
export type ImHereCodeFault = 'malformed' | 'signature' | 'version' | 'expired';

export type ImHereCodeRead =
  | { ok: true; claims: ImHereCodeClaims; codeId: string }
  | { ok: false; reason: ImHereCodeFault };

/** Signs a code for `claims`. Throws on ids that are not uuids, a bad expiry or an empty secret. */
export function issueImHereCode(
  claims: ImHereCodeClaims,
  secret: string,
): string {
  if (!secret) throw new Error('An I’m here code needs a secret');
  const expiry = claims.expiresAt.getTime() / 1000;
  if (!Number.isFinite(expiry) || expiry < 0 || expiry > 0xffffffff) {
    throw new Error('An I’m here code needs an expiry in range');
  }
  const payload = Buffer.alloc(PAYLOAD_BYTES);
  payload[0] = IM_HERE_CODE_VERSION;
  uuidBytes(claims.dateId).copy(payload, 1);
  uuidBytes(claims.userId).copy(payload, 1 + UUID_BYTES);
  payload.writeUInt32BE(Math.floor(expiry), 1 + 2 * UUID_BYTES);
  return Buffer.concat([payload, mac(payload, secret)]).toString('base64url');
}

/**
 * Reads and checks a scanned code: its shape, its MAC (constant time), its version, its expiry.
 * `codeId` is a one-way id of the code (a hash of its bytes, not a part of them) for the stored row.
 */
export function readImHereCode(
  token: string,
  secret: string,
  now: Date,
): ImHereCodeRead {
  if (typeof token !== 'string' || !BASE64URL.test(token)) {
    return { ok: false, reason: 'malformed' };
  }
  const bytes = Buffer.from(token, 'base64url');
  // A second spelling of the same bytes (unused trailing bits set) is not ours.
  if (bytes.length !== TOKEN_BYTES || bytes.toString('base64url') !== token) {
    return { ok: false, reason: 'malformed' };
  }
  const payload = bytes.subarray(0, PAYLOAD_BYTES);
  const given = bytes.subarray(PAYLOAD_BYTES);
  if (!secret || !timingSafeEqual(given, mac(payload, secret))) {
    return { ok: false, reason: 'signature' };
  }
  if (payload[0] !== IM_HERE_CODE_VERSION) {
    return { ok: false, reason: 'version' };
  }
  const expiresAt = new Date(payload.readUInt32BE(1 + 2 * UUID_BYTES) * 1000);
  if (now.getTime() >= expiresAt.getTime()) {
    return { ok: false, reason: 'expired' };
  }
  return {
    ok: true,
    claims: {
      dateId: uuidString(payload.subarray(1, 1 + UUID_BYTES)),
      userId: uuidString(payload.subarray(1 + UUID_BYTES, 1 + 2 * UUID_BYTES)),
      expiresAt,
    },
    codeId: createHash('sha256').update(bytes).digest('hex').slice(0, 32),
  };
}

/** The NODE_ENVs that may run on the committed dev-only secret. Every other value fails closed. */
const DEV_SECRET_ENVS: readonly string[] = ['local', 'test'];

/**
 * The secret codes are signed with: `IM_HERE_CODE_SECRET`, required in every NODE_ENV but `local`
 * and `test` (the boot validation refuses to start without it, and this throws as a second guard,
 * also for an unknown or missing NODE_ENV). Only local runs and the test suites fall back to the
 * fixed dev-only secret, so they need no extra setup.
 */
export function imHereCodeSecret(env: {
  secret?: string;
  nodeEnv?: string;
}): string {
  const secret = env.secret?.trim();
  if (secret) return secret;
  if (env.nodeEnv && DEV_SECRET_ENVS.includes(env.nodeEnv)) {
    return IM_HERE_CODE_DEV_SECRET;
  }
  throw new Error(
    `IM_HERE_CODE_SECRET is required when NODE_ENV is ${env.nodeEnv || 'unset'}`,
  );
}

function mac(payload: Buffer, secret: string): Buffer {
  return createHmac('sha256', secret)
    .update(CONTEXT)
    .update(payload)
    .digest()
    .subarray(0, MAC_BYTES);
}

function uuidBytes(id: string): Buffer {
  if (!UUID.test(id)) throw new Error('An I’m here code needs uuid ids');
  return Buffer.from(id.replace(/-/g, ''), 'hex');
}

function uuidString(bytes: Buffer): string {
  const hex = bytes.toString('hex');
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
}

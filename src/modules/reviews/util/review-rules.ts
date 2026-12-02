/**
 * The rules of Review 01, the normal review (SHOWUP-203), as pure functions. They mirror the
 * reference's `complete()` and its branch flags: a person is asked only what is SHOWN, and a hidden or
 * unasked answer in the body is refused rather than ignored, so the store can never hold an answer
 * the screen did not ask for.
 *
 * NULL IS NEVER AN ANSWER. A key sent as JSON null counts as MISSING where the question is required
 * and as an UNASKED ANSWER (refused) where it is not asked; only an absent key means "not sent".
 *
 * LATE AND NO ARE STORED AS GIVEN (controller ruling). The follow-up fields under the two attendance
 * questions (how late, heads-up, the waiting branch) arrive with Review 02, which extends
 * `checkNormalReview`. A row stored before then lacks them by design, and no amend path exists: the
 * release holds Reviews 01 to 03 together and `REVIEW_BLOCK_ENABLED` is off until then.
 */

/** Registry section 48 `attendance`. */
export const ATTENDANCE = ['on_time', 'late', 'no'] as const;
export type Attendance = (typeof ATTENDANCE)[number];

/** Registry section 50 `review_vibe`. */
export const REVIEW_VIBES = ['see_again', 'no_spark', 'not_my_vibe'] as const;
export type ReviewVibe = (typeof REVIEW_VIBES)[number];

/** Registry section 51 `charm_id`: the 16 charms, in the order the screen shows them. */
export const CHARM_IDS = [
  'spark',
  'butterflies',
  'greenflag',
  'laugh',
  'listener',
  'vibes',
  'safe',
  'curious',
  'easytalk',
  'seen',
  'connection',
  'kind',
  'energy',
  'easygoing',
  'romantic',
  'confident',
] as const;
export type CharmId = (typeof CHARM_IDS)[number];

/** The most a "where did you meet" answer may hold. */
export const MAX_PLACE_TEXT = 200;

const HH_MM = /^([01]\d|2[0-3]):[0-5]\d$/;

/** What a client may send for the normal review. Every key is optional: which are required depends on the answers. */
export interface ReviewAnswersInput {
  selfAttendance?: string;
  partnerAttendance?: string;
  metAtPlace?: boolean;
  metAtTime?: boolean;
  metPlaceText?: string;
  metTime?: string;
  vibe?: string;
  charmIds?: string[];
}

/** The answers as stored: a question that was not asked is null (never false). */
export interface ReviewAnswers {
  selfAttendance: Attendance;
  partnerAttendance: Attendance;
  metAtPlace: boolean | null;
  metAtTime: boolean | null;
  metPlaceText: string | null;
  metTime: string | null;
  vibe: ReviewVibe | null;
  charmIds: CharmId[];
}

export type ReviewCheck =
  | { ok: true; answers: ReviewAnswers }
  | { ok: false; message: string };

const refuse = (message: string): ReviewCheck => ({ ok: false, message });

/**
 * Whether place, time and the vibe are asked: only when both people were there. A No for yourself
 * drops them (the reference's `selfNo`); a No for the partner is Review 02's waiting branch, which
 * drops them too (`showNoShow`). Late still asks them.
 */
export function shownQuestions(self: Attendance, partner: Attendance): boolean {
  return self !== 'no' && partner !== 'no';
}

/** Charms are a gift: they follow the two positive verdicts only. */
export function charmsAllowed(vibe: ReviewVibe | null): boolean {
  return vibe === 'see_again' || vibe === 'no_spark';
}

const isAttendance = (v: unknown): v is Attendance =>
  (ATTENDANCE as readonly unknown[]).includes(v);
const isVibe = (v: unknown): v is ReviewVibe =>
  (REVIEW_VIBES as readonly unknown[]).includes(v);
const isCharm = (v: unknown): v is CharmId =>
  (CHARM_IDS as readonly unknown[]).includes(v);

/**
 * Check a `normal` review's body against the branch it falls on. Returns the answers to store, with
 * the place text trimmed and the charms deduplicated, or the first rule it breaks.
 */
export function checkNormalReview(input: ReviewAnswersInput): ReviewCheck {
  const { selfAttendance: self, partnerAttendance: partner } = input;
  if (typeof self !== 'string') return refuse('selfAttendance is required');
  if (typeof partner !== 'string') {
    return refuse('partnerAttendance is required');
  }
  if (!isAttendance(self)) return refuse('selfAttendance is not a known value');
  if (!isAttendance(partner)) {
    return refuse('partnerAttendance is not a known value');
  }

  if (!shownQuestions(self, partner)) {
    const unasked =
      input.metAtPlace !== undefined ||
      input.metAtTime !== undefined ||
      input.metPlaceText !== undefined ||
      input.metTime !== undefined ||
      input.vibe !== undefined ||
      (input.charmIds !== undefined &&
        !(Array.isArray(input.charmIds) && input.charmIds.length === 0));
    if (unasked) {
      return refuse(
        'place, time, vibe and charms were not asked for this answer',
      );
    }
    return {
      ok: true,
      answers: {
        selfAttendance: self,
        partnerAttendance: partner,
        metAtPlace: null,
        metAtTime: null,
        metPlaceText: null,
        metTime: null,
        vibe: null,
        charmIds: [],
      },
    };
  }

  if (typeof input.metAtPlace !== 'boolean') {
    return refuse('metAtPlace is required');
  }
  if (typeof input.metAtTime !== 'boolean') {
    return refuse('metAtTime is required');
  }
  if (typeof input.vibe !== 'string') return refuse('vibe is required');
  if (!isVibe(input.vibe)) return refuse('vibe is not a known value');

  let metPlaceText: string | null = null;
  if (input.metAtPlace) {
    if (input.metPlaceText !== undefined) {
      return refuse('metPlaceText was not asked: the place was met');
    }
  } else {
    const text =
      typeof input.metPlaceText === 'string' ? input.metPlaceText.trim() : '';
    if (text === '') {
      return refuse('metPlaceText is required when the place was not met');
    }
    if (text.length > MAX_PLACE_TEXT) return refuse('metPlaceText is too long');
    metPlaceText = text;
  }

  let metTime: string | null = null;
  if (input.metAtTime) {
    if (input.metTime !== undefined) {
      return refuse('metTime was not asked: the time was met');
    }
  } else {
    if (typeof input.metTime !== 'string' || !HH_MM.test(input.metTime)) {
      return refuse('metTime is required as HH:mm when the time was not met');
    }
    metTime = input.metTime;
  }

  // Absent means none; null (or any non-array) is refused, never read as none.
  const picked: unknown = input.charmIds === undefined ? [] : input.charmIds;
  if (!Array.isArray(picked) || !picked.every(isCharm)) {
    return refuse('charmIds holds an id that is not a charm');
  }
  if (picked.length > 0 && !charmsAllowed(input.vibe)) {
    return refuse('charmIds are asked only after see_again or no_spark');
  }

  return {
    ok: true,
    answers: {
      selfAttendance: self,
      partnerAttendance: partner,
      metAtPlace: input.metAtPlace,
      metAtTime: input.metAtTime,
      metPlaceText,
      metTime,
      vibe: input.vibe,
      charmIds: [...new Set(picked)],
    },
  };
}

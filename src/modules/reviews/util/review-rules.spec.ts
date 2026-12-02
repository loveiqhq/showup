import {
  ATTENDANCE,
  CHARM_IDS,
  REVIEW_VIBES,
  checkNormalReview,
  shownQuestions,
  type ReviewAnswersInput,
} from './review-rules';

const ok: ReviewAnswersInput = {
  selfAttendance: 'on_time',
  partnerAttendance: 'on_time',
  metAtPlace: true,
  metAtTime: true,
  vibe: 'see_again',
};
const bad = (input: ReviewAnswersInput) => {
  const r = checkNormalReview(input);
  if (r.ok) throw new Error('expected a refusal');
  return r.message;
};
const good = (input: ReviewAnswersInput) => {
  const r = checkNormalReview(input);
  if (!r.ok) throw new Error(`expected ok, got: ${r.message}`);
  return r.answers;
};

describe('registry value sets', () => {
  it('match enums.json 48, 50 and 51, in order', () => {
    expect(ATTENDANCE).toEqual(['on_time', 'late', 'no']);
    expect(REVIEW_VIBES).toEqual(['see_again', 'no_spark', 'not_my_vibe']);
    expect(CHARM_IDS).toEqual([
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
    ]);
  });
});

describe('shownQuestions', () => {
  it('asks place, time and vibe only when both people showed up (Late counts)', () => {
    expect(shownQuestions('on_time', 'on_time')).toBe(true);
    expect(shownQuestions('late', 'late')).toBe(true);
  });
  it('a No for yourself drops them (the reference: selfNo)', () => {
    expect(shownQuestions('no', 'on_time')).toBe(false);
    expect(shownQuestions('no', 'no')).toBe(false);
  });
  it("a No for the partner is Review 02's waiting branch, so they are not asked either", () => {
    expect(shownQuestions('on_time', 'no')).toBe(false);
  });
});

describe('checkNormalReview', () => {
  it('accepts a full answer set and stores nothing absent', () => {
    expect(good(ok)).toEqual({
      selfAttendance: 'on_time',
      partnerAttendance: 'on_time',
      metAtPlace: true,
      metAtTime: true,
      metPlaceText: null,
      metTime: null,
      vibe: 'see_again',
      charmIds: [],
    });
  });

  it.each([
    'selfAttendance',
    'partnerAttendance',
    'metAtPlace',
    'metAtTime',
    'vibe',
  ] as const)('requires %s', (key) => {
    expect(bad({ ...ok, [key]: undefined })).toMatch(/required/i);
  });

  it('rejects an id outside the registry sets', () => {
    expect(bad({ ...ok, selfAttendance: 'early' })).toMatch(/selfAttendance/);
    expect(bad({ ...ok, vibe: 'love' })).toMatch(/vibe/);
  });

  it('place No needs a non-blank place text, which is trimmed', () => {
    expect(bad({ ...ok, metAtPlace: false })).toMatch(/metPlaceText/);
    expect(bad({ ...ok, metAtPlace: false, metPlaceText: '   ' })).toMatch(
      /metPlaceText/,
    );
    expect(
      good({ ...ok, metAtPlace: false, metPlaceText: '  Cafe Mitte ' })
        .metPlaceText,
    ).toBe('Cafe Mitte');
  });

  it('place Yes refuses a place text (an unasked answer)', () => {
    expect(bad({ ...ok, metPlaceText: 'Cafe Mitte' })).toMatch(/metPlaceText/);
  });

  it('time No needs an HH:mm time', () => {
    expect(bad({ ...ok, metAtTime: false })).toMatch(/metTime/);
    expect(bad({ ...ok, metAtTime: false, metTime: '7pm' })).toMatch(/metTime/);
    expect(bad({ ...ok, metAtTime: false, metTime: '24:00' })).toMatch(
      /metTime/,
    );
    expect(good({ ...ok, metAtTime: false, metTime: '19:05' }).metTime).toBe(
      '19:05',
    );
    expect(good({ ...ok, metAtTime: false, metTime: '00:00' }).metTime).toBe(
      '00:00',
    );
  });

  it('time Yes refuses a typed time', () => {
    expect(bad({ ...ok, metTime: '19:00' })).toMatch(/metTime/);
  });

  it('charms are optional, only after see_again or no_spark, deduplicated, registry ids only', () => {
    expect(good({ ...ok, charmIds: [] }).charmIds).toEqual([]);
    expect(
      good({ ...ok, charmIds: ['spark', 'kind', 'spark'] }).charmIds,
    ).toEqual(['spark', 'kind']);
    expect(
      good({ ...ok, vibe: 'no_spark', charmIds: ['laugh'] }).charmIds,
    ).toEqual(['laugh']);
    expect(bad({ ...ok, vibe: 'not_my_vibe', charmIds: ['spark'] })).toMatch(
      /charmIds/,
    );
    expect(bad({ ...ok, charmIds: ['sparkle'] })).toMatch(/charmIds/);
  });

  it('an empty charm list is fine after not_my_vibe', () => {
    expect(good({ ...ok, vibe: 'not_my_vibe', charmIds: [] }).charmIds).toEqual(
      [],
    );
  });

  it('Late and No attendance are accepted as values, with no follow-ups asked', () => {
    expect(good({ ...ok, selfAttendance: 'late' }).selfAttendance).toBe('late');
    const noSelf = good({
      selfAttendance: 'no',
      partnerAttendance: 'on_time',
    });
    expect(noSelf).toMatchObject({
      metAtPlace: null,
      metAtTime: null,
      metPlaceText: null,
      metTime: null,
      vibe: null,
      charmIds: [],
    });
    expect(
      good({ selfAttendance: 'on_time', partnerAttendance: 'no' }).vibe,
    ).toBeNull();
  });

  it('refuses place, time, vibe or charms that were not asked after a No', () => {
    for (const extra of [
      { metAtPlace: true },
      { metAtTime: true },
      { vibe: 'see_again' as const },
      { charmIds: ['spark'] },
      { metPlaceText: 'x' },
      { metTime: '19:00' },
    ]) {
      expect(
        bad({ selfAttendance: 'no', partnerAttendance: 'on_time', ...extra }),
      ).toMatch(/not asked/i);
      expect(
        bad({ selfAttendance: 'on_time', partnerAttendance: 'no', ...extra }),
      ).toMatch(/not asked/i);
    }
  });

  it('an empty charm list after a No is not an unasked answer', () => {
    expect(
      good({ selfAttendance: 'no', partnerAttendance: 'no', charmIds: [] })
        .charmIds,
    ).toEqual([]);
  });
});

describe('null is never an answer', () => {
  const KEYS = [
    'selfAttendance',
    'partnerAttendance',
    'metAtPlace',
    'metAtTime',
    'metPlaceText',
    'metTime',
    'vibe',
    'charmIds',
  ] as const;
  const withNull = (base: ReviewAnswersInput, key: (typeof KEYS)[number]) => ({
    ...base,
    [key]: null,
  });
  const full: ReviewAnswersInput = {
    ...ok,
    metAtPlace: false,
    metPlaceText: 'Cafe Mitte',
    metAtTime: false,
    metTime: '19:30',
    charmIds: ['spark'],
  };

  it.each([
    'selfAttendance',
    'partnerAttendance',
    'metAtPlace',
    'metAtTime',
    'vibe',
  ] as const)('null for the required %s counts as missing', (key) => {
    expect(bad(withNull(ok, key))).toMatch(/required/i);
  });

  it('null for a required follow-up is missing (place text, time)', () => {
    expect(bad(withNull(full, 'metPlaceText'))).toMatch(/metPlaceText/);
    expect(bad(withNull(full, 'metTime'))).toMatch(/metTime/);
  });

  it('null for a key that is not asked is refused, like an unasked answer', () => {
    expect(bad(withNull(ok, 'metPlaceText'))).toMatch(/metPlaceText/);
    expect(bad(withNull(ok, 'metTime'))).toMatch(/metTime/);
    expect(bad(withNull({ ...ok, vibe: 'not_my_vibe' }, 'charmIds'))).toMatch(
      /charmIds/,
    );
    expect(bad(withNull(ok, 'charmIds'))).toMatch(/charmIds/);
  });

  it.each(KEYS.filter((k) => !k.endsWith('Attendance')))(
    'null for %s after a No is refused as not asked',
    (key) => {
      const base = { selfAttendance: 'no', partnerAttendance: 'on_time' };
      expect(bad(withNull(base, key))).toMatch(/not asked/i);
    },
  );

  it('no input, null or otherwise, yields an answer set with a required answer NULL', () => {
    const values: unknown[] = [
      undefined,
      null,
      true,
      false,
      '',
      'x',
      'on_time',
      'no',
      'see_again',
      '19:30',
      [],
      ['spark'],
    ];
    const keys = KEYS;
    // Every single-key and two-key combination over a spread of values, on top of a valid base.
    const bases: ReviewAnswersInput[] = [ok, full];
    for (const base of bases) {
      for (const a of keys) {
        for (const va of values) {
          for (const b of keys) {
            for (const vb of values) {
              const input = { ...base, [a]: va, [b]: vb };
              const r = checkNormalReview(input);
              if (!r.ok) continue;
              const x = r.answers;
              expect(x.selfAttendance).not.toBeNull();
              expect(x.partnerAttendance).not.toBeNull();
              if (shownQuestions(x.selfAttendance, x.partnerAttendance)) {
                expect(x.metAtPlace).not.toBeNull();
                expect(x.metAtTime).not.toBeNull();
                expect(x.vibe).not.toBeNull();
                if (x.metAtPlace === false) expect(x.metPlaceText).toBeTruthy();
                if (x.metAtTime === false) expect(x.metTime).toBeTruthy();
              } else {
                expect([
                  x.metAtPlace,
                  x.metAtTime,
                  x.vibe,
                  x.metPlaceText,
                  x.metTime,
                ]).toEqual([null, null, null, null, null]);
              }
            }
          }
        }
      }
    }
  });
});

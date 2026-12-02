import { sanitizeProperties } from './privacy';
import { RATING_SUBMITTED, ratingSubmittedEvent } from './review-events';
import { isProhibitedKey } from '../../../common/privacy/prohibited-fields';
import type { ReviewAnswers } from '../../reviews/util/review-rules';

const full: ReviewAnswers = {
  selfAttendance: 'on_time',
  partnerAttendance: 'late',
  metAtPlace: false,
  metAtTime: false,
  metPlaceText: 'Cafe Krone',
  metTime: '19:30',
  vibe: 'see_again',
  charmIds: ['spark', 'kind'],
};
const input = (answers: ReviewAnswers) => ({
  dateId: 'd1',
  variant: 'normal',
  endReason: 'met',
  answers,
});

describe('ratingSubmittedEvent', () => {
  it('carries exactly the registry fields of a full normal review', () => {
    expect(ratingSubmittedEvent(input(full))).toEqual({
      eventName: RATING_SUBMITTED,
      properties: {
        date_id: 'd1',
        variant: 'normal',
        end_reason: 'met',
        self_attendance: 'on_time',
        partner_attendance: 'late',
        met_at_place: false,
        met_at_time: false,
        vibe: 'see_again',
        would_meet_again: true,
        charm_ids: ['spark', 'kind'],
        charm_count: 2,
      },
    });
    expect(RATING_SUBMITTED).toBe('rating_submitted');
  });

  it('would_meet_again is false for no_spark and not_my_vibe, never absent while the vibe is there', () => {
    for (const vibe of ['no_spark', 'not_my_vibe'] as const) {
      const p = ratingSubmittedEvent(
        input({ ...full, vibe, charmIds: [] }),
      ).properties;
      expect(p.would_meet_again).toBe(false);
      expect(p.vibe).toBe(vibe);
    }
  });

  it('leaves a question that was not asked ABSENT, not false and not null', () => {
    const none: ReviewAnswers = {
      selfAttendance: 'no',
      partnerAttendance: 'on_time',
      metAtPlace: null,
      metAtTime: null,
      metPlaceText: null,
      metTime: null,
      vibe: null,
      charmIds: [],
    };
    const p = ratingSubmittedEvent(input(none)).properties;
    expect(Object.keys(p).sort()).toEqual(
      [
        'charm_count',
        'charm_ids',
        'date_id',
        'end_reason',
        'partner_attendance',
        'self_attendance',
        'variant',
      ].sort(),
    );
    expect(p.charm_ids).toEqual([]);
    expect(p.charm_count).toBe(0);
    expect(Object.values(p)).not.toContain(null);
    expect(Object.values(p)).not.toContain(undefined);
  });

  it('never carries the place or the time typed, in any key or value', () => {
    const p = ratingSubmittedEvent(input(full)).properties;
    const text = JSON.stringify(p);
    expect(text).not.toContain('Cafe Krone');
    expect(text).not.toContain('19:30');
    for (const key of Object.keys(p)) {
      expect(key).not.toMatch(/text|met_time|met_place/);
    }
  });

  it('the free-text keys are on the prohibited list, so the sanitiser strips them if one ever slips in', () => {
    for (const key of [
      'met_place_text',
      'metPlaceText',
      'met_time_text',
      'metTimeText',
      'met_time',
      'metTime',
    ]) {
      expect(isProhibitedKey(key)).toBe(true);
    }
    expect(
      sanitizeProperties({ met_place_text: 'x', met_time: '19:00', vibe: 'a' }),
    ).toEqual({ vibe: 'a' });
    // The registry's own keys are untouched by the new rule.
    expect(isProhibitedKey('met_at_place')).toBe(false);
    expect(isProhibitedKey('met_at_time')).toBe(false);
  });
});

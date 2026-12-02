/**
 * Review analytics events (Review 01, SHOWUP-203, registry 1.4.41 / taxonomy 1.4.36). A pure builder,
 * so the event name and property shape are defined and tested in one place.
 */

import type { ReviewAnswers } from '../../reviews/util/review-rules';

export const RATING_SUBMITTED = 'rating_submitted';

/**
 * `rating_submitted` (server, once per stored review). Only the fields of the questions that were
 * shown: one that was not asked is ABSENT, never `false` or `null`. `charm_ids` is `[]` when none were
 * sent or the question was not shown (the registry). `would_meet_again` is `vibe == see_again`.
 *
 * NEVER the place or the time the person typed (kept apart, internal only), and never the match's id.
 * The answers carry them, so each key is copied by name rather than spread.
 */
export function ratingSubmittedEvent(p: {
  dateId: string;
  variant: string;
  endReason: string;
  answers: ReviewAnswers;
}): { eventName: string; properties: Record<string, unknown> } {
  const a = p.answers;
  const properties: Record<string, unknown> = {
    date_id: p.dateId,
    variant: p.variant,
    end_reason: p.endReason,
    self_attendance: a.selfAttendance,
    partner_attendance: a.partnerAttendance,
  };
  if (a.metAtPlace !== null) properties.met_at_place = a.metAtPlace;
  if (a.metAtTime !== null) properties.met_at_time = a.metAtTime;
  if (a.vibe !== null) {
    properties.vibe = a.vibe;
    properties.would_meet_again = a.vibe === 'see_again';
  }
  properties.charm_ids = [...a.charmIds];
  properties.charm_count = a.charmIds.length;
  return { eventName: RATING_SUBMITTED, properties };
}

/**
 * What a date the SERVER closed is for one person (Date 09 `kase`, SHOWUP-218; Date 12, SHOWUP-219),
 * decided once from the facts at the close and stored, so a later review can never change it.
 */
export enum EndCase {
  /** Date 09 A: met for a fact (a scan or "{name} is here"). */
  Met = 'met',
  /** Date 09 B: both tapped I'm here, no scan. */
  Both = 'both',
  /** Date 09 C: only this person tapped. */
  You = 'you',
  /** Date 09 D: only the other person tapped. */
  Other = 'other',
  /** Date 09 E: nobody tapped. */
  None = 'none',
  /** Date 12 A: the other account went before the meet time. */
  GoneBeforeMeet = 'gone_before_meet',
  /** Date 12 B: from the meet time, with this person's own I'm here. */
  GoneHere = 'gone_here',
  /** Date 12 C: from the meet time, without it. */
  GoneNotHere = 'gone_not_here',
}

/** Date 09: the case of the person whose own I'm here is `youHere`. */
export function timedOutCase(facts: {
  met: boolean;
  youHere: boolean;
  partnerHere: boolean;
}): EndCase {
  if (facts.met) return EndCase.Met;
  if (facts.youHere) return facts.partnerHere ? EndCase.Both : EndCase.You;
  return facts.partnerHere ? EndCase.Other : EndCase.None;
}

/** Date 12: the remaining person's case. */
export function accountGoneCase(facts: {
  meetAt: Date;
  now: Date;
  youHere: boolean;
}): EndCase {
  if (facts.now.getTime() < facts.meetAt.getTime())
    return EndCase.GoneBeforeMeet;
  return facts.youHere ? EndCase.GoneHere : EndCase.GoneNotHere;
}

/** Whether this person owes a review (flow 10): Date 09's A to C, never D, E or Date 12. */
export function reviewPendingFor(endCase: EndCase): boolean {
  return (
    endCase === EndCase.Met ||
    endCase === EndCase.Both ||
    endCase === EndCase.You
  );
}

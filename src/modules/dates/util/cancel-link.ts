/**
 * Why the Date screen's Cancel my date link is gone for good (Date 01 update, R7): the viewer
 * suggested another time, or told the other person they can't make it today. From then on the way
 * out is calling it off together in the chat.
 */
export enum CancelLinkGoneCause {
  SuggestedTime = 'suggested_time',
  CantMakeIt = 'cant_make_it',
}

/** Both facts give `cant_make_it`: the stronger statement wins, as the reference checks it first. */
export function cancelLinkGoneCause(f: {
  suggestedTime: boolean;
  cantMakeIt: boolean;
}): CancelLinkGoneCause | null {
  if (f.cantMakeIt) return CancelLinkGoneCause.CantMakeIt;
  if (f.suggestedTime) return CancelLinkGoneCause.SuggestedTime;
  return null;
}

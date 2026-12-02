import {
  reviewVariantOf,
  type ReviewVariant,
  type ReviewVariantRow,
} from './review-variant';

/**
 * The review variants that BLOCK Search, Likes and Instant while unsent (Review 01, SHOWUP-203).
 *
 * Only `normal` today: `claimed_*`, `uncomfortable` and `you_no_show` reviews cannot be sent yet (the
 * server answers 409 `review_variant_unsupported`), so blocking those people would lock them out for
 * good. Reviews 03, 04 and 05 each build one of them and widen THIS list, nowhere else.
 */
export const BLOCKING_VARIANTS: readonly ReviewVariant[] = ['normal'];

/** A date as the block needs it: the variant inputs, and whether this person's own review exists. */
export interface ReviewBlockRow extends ReviewVariantRow {
  ownReviewSent: boolean;
}

/**
 * Whether `userId` is blocked: some date of theirs owes a blocking-variant review that they have not
 * sent. Their own row only: the other person's review is irrelevant, and there is no timeout, so an
 * old ended date blocks as firmly as yesterday's.
 */
export function isReviewBlocked(
  rows: readonly ReviewBlockRow[],
  userId: string,
): boolean {
  return rows.some((row) => {
    if (row.ownReviewSent) return false;
    const variant = reviewVariantOf(row, userId);
    return variant != null && BLOCKING_VARIANTS.includes(variant);
  });
}

/** The `REVIEW_BLOCK_ENABLED` switch: on only for `true` (any case); off by default (Esma's D2). */
export function reviewBlockEnabled(flag: string | undefined): boolean {
  return flag?.trim().toLowerCase() === 'true';
}

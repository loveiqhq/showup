/**
 * How long the date-proof records keep a stored location (Date 03; ticket *Data and legal*: at least
 * a year for legal claims, then deleted). Shared by the old arrival check-in sweep (its rows go) and
 * the I'm here sweep (the point goes, the confirmed fact stays). Pure: the jobs pass the clock in.
 */

/**
 * The instant one calendar year before `now`. 29 February clamps to 28 February: `setUTCFullYear`
 * alone would roll to 1 March.
 */
export function retentionCutoff(now: Date): Date {
  const cutoff = new Date(now.getTime());
  const leapDay = cutoff.getUTCMonth() === 1 && cutoff.getUTCDate() === 29;
  if (leapDay) cutoff.setUTCDate(28);
  cutoff.setUTCFullYear(cutoff.getUTCFullYear() - 1);
  return cutoff;
}
